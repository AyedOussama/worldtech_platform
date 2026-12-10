package fr.entreprise.maintenance.features.assignments.infrastructure;

import java.math.BigDecimal;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import fr.entreprise.maintenance.features.assignments.domain.AssignmentFailure;
import fr.entreprise.maintenance.features.assignments.domain.AssignmentStore;
import fr.entreprise.maintenance.features.assignments.domain.MissionApplication;
import fr.entreprise.maintenance.features.assignments.domain.MissionAssignment;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

@Repository
@Transactional(propagation=Propagation.MANDATORY)
public class JdbcAssignmentStore implements AssignmentStore {
    private static final String APPLICATION="SELECT application_id,account_id,mission_id,technician_user_id,state,seen_financial_revision,version,"
            +"created_at,updated_at FROM app.mission_application";
    private static final String ASSIGNMENT="SELECT assignment_id,account_id,mission_id,application_id,technician_user_id,state,"
            +"selected_financial_revision,selected_by,reserved_at,expires_at,decided_at,accepted_financial_revision,accepted_remuneration,"
            +"accepted_expenses,release_reason,version FROM app.mission_assignment";
    private final JdbcTemplate jdbc;
    public JdbcAssignmentStore(JdbcTemplate jdbc) { this.jdbc=jdbc; }

    @Override public Optional<MissionApplication> lockApplicationOf(UUID mission,UUID technician) {
        return jdbc.query(APPLICATION+" WHERE mission_id=? AND technician_user_id=? FOR UPDATE",JdbcAssignmentStore::application,mission,technician)
                .stream().findFirst();
    }
    @Override public MissionApplication lockApplication(UUID mission,UUID application) {
        return jdbc.query(APPLICATION+" WHERE mission_id=? AND application_id=? FOR UPDATE",JdbcAssignmentStore::application,mission,application)
                .stream().findFirst().orElseThrow(()->new AssignmentFailure(AssignmentFailure.Code.APPLICATION_NOT_FOUND));
    }
    @Override public MissionApplication createApplication(UUID account,UUID mission,UUID technician,long seen,Instant now) {
        UUID id=UUID.randomUUID();
        jdbc.update("INSERT INTO app.mission_application(application_id,account_id,mission_id,technician_user_id,state,seen_financial_revision,"
                        +"version,created_at,updated_at) VALUES (?,?,?,?,'SUBMITTED',?,0,?,?)",
                id,account,mission,technician,seen,ts(now),ts(now));
        var created=lockApplication(mission,id);
        history(created,technician,now);
        return created;
    }
    @Override public MissionApplication changeApplication(MissionApplication current,MissionApplication.State target,long seen,UUID actor,Instant now) {
        updated(jdbc.update("UPDATE app.mission_application SET state=?,seen_financial_revision=?,version=version+1,updated_at=? "
                        +"WHERE application_id=? AND version=?",target.name(),seen,ts(now),current.applicationId(),current.version()));
        var changed=lockApplication(current.missionId(),current.applicationId());
        history(changed,actor,now);
        return changed;
    }
    @Override public int markOthersNotSelected(UUID mission,UUID kept,UUID actor,Instant now) {
        var others=jdbc.query(APPLICATION+" WHERE mission_id=? AND application_id<>? AND state='SUBMITTED' ORDER BY application_id FOR UPDATE",
                JdbcAssignmentStore::application,mission,kept);
        for(var other:others) { changeApplication(other,MissionApplication.State.NOT_SELECTED,other.seenFinancialRevision(),actor,now); }
        return others.size();
    }
    @Override public Optional<MissionAssignment> lockActive(UUID mission) {
        return jdbc.query(ASSIGNMENT+" WHERE mission_id=? AND state IN ('RESERVED','CONFIRMED') FOR UPDATE",JdbcAssignmentStore::assignment,mission)
                .stream().findFirst();
    }
    @Override public Optional<UUID> missionOf(UUID assignment) {
        return jdbc.query("SELECT mission_id FROM app.mission_assignment WHERE assignment_id=?",(row,index)->row.getObject(1,UUID.class),assignment)
                .stream().findFirst();
    }
    @Override public MissionAssignment lockAssignment(UUID assignment) {
        return jdbc.query(ASSIGNMENT+" WHERE assignment_id=? FOR UPDATE",JdbcAssignmentStore::assignment,assignment)
                .stream().findFirst().orElseThrow(()->new AssignmentFailure(AssignmentFailure.Code.ASSIGNMENT_NOT_FOUND));
    }
    @Override public MissionAssignment createAssignment(MissionApplication application,long revision,UUID selectedBy,Instant now,Instant expires) {
        UUID id=UUID.randomUUID();
        jdbc.update("INSERT INTO app.mission_assignment(assignment_id,account_id,mission_id,application_id,technician_user_id,state,"
                        +"selected_financial_revision,selected_by,reserved_at,expires_at,version) VALUES (?,?,?,?,?,'RESERVED',?,?,?,?,0)",
                id,application.accountId(),application.missionId(),application.applicationId(),application.technicianUserId(),
                revision,selectedBy,ts(now),ts(expires));
        return lockAssignment(id);
    }
    @Override public MissionAssignment decide(MissionAssignment current,MissionAssignment.State target,Instant now) {
        if(target!=MissionAssignment.State.DECLINED && target!=MissionAssignment.State.EXPIRED) { throw AssignmentFailure.invalid(); }
        updated(jdbc.update("UPDATE app.mission_assignment SET state=?,decided_at=?,version=version+1 WHERE assignment_id=? AND version=? AND state='RESERVED'",
                target.name(),ts(now),current.assignmentId(),current.version()));
        return lockAssignment(current.assignmentId());
    }
    @Override public MissionAssignment confirm(MissionAssignment current,long revision,BigDecimal remuneration,BigDecimal expenses,Instant now) {
        updated(jdbc.update("UPDATE app.mission_assignment SET state='CONFIRMED',decided_at=?,accepted_financial_revision=?,accepted_remuneration=?,"
                        +"accepted_expenses=?,accepted_currency='EUR',accepted_tax_basis='HT',version=version+1 "
                        +"WHERE assignment_id=? AND version=? AND state='RESERVED'",
                ts(now),revision,remuneration,expenses,current.assignmentId(),current.version()));
        return lockAssignment(current.assignmentId());
    }
    @Override public MissionAssignment release(MissionAssignment current,UUID actor,String reason,Instant now) {
        updated(jdbc.update("UPDATE app.mission_assignment SET state='RELEASED',decided_at=?,released_by=?,release_reason=?,version=version+1 "
                        +"WHERE assignment_id=? AND version=? AND state IN ('RESERVED','CONFIRMED')",
                ts(now),actor,reason,current.assignmentId(),current.version()));
        return lockAssignment(current.assignmentId());
    }
    @Override public List<MissionApplication> applications(UUID mission,MissionApplication.State state,int offset,int size) {
        return jdbc.query(APPLICATION+" WHERE mission_id=? AND (?::varchar IS NULL OR state=?) ORDER BY created_at,application_id LIMIT ? OFFSET ?",
                JdbcAssignmentStore::application,mission,name(state),name(state),size,offset);
    }
    @Override public long countApplications(UUID mission,MissionApplication.State state) {
        return jdbc.queryForObject("SELECT count(*) FROM app.mission_application WHERE mission_id=? AND (?::varchar IS NULL OR state=?)",
                Long.class,mission,name(state),name(state));
    }
    @Override public List<MissionAssignment> assignments(UUID mission,int offset,int size) {
        return jdbc.query(ASSIGNMENT+" WHERE mission_id=? ORDER BY reserved_at DESC,assignment_id LIMIT ? OFFSET ?",JdbcAssignmentStore::assignment,mission,size,offset);
    }
    @Override public long countAssignments(UUID mission) {
        return jdbc.queryForObject("SELECT count(*) FROM app.mission_assignment WHERE mission_id=?",Long.class,mission);
    }
    @Override public List<MissionApplication> submittedApplications(int limit) {
        return jdbc.query(APPLICATION+" WHERE state='SUBMITTED' ORDER BY created_at DESC,application_id LIMIT ?",JdbcAssignmentStore::application,limit);
    }
    @Override public List<MissionApplication> technicianApplications(UUID technician,int offset,int size) {
        return jdbc.query(APPLICATION+" WHERE technician_user_id=? ORDER BY updated_at DESC,application_id LIMIT ? OFFSET ?",
                JdbcAssignmentStore::application,technician,size,offset);
    }
    @Override public List<MissionAssignment> technicianAssignments(UUID technician,int offset,int size) {
        return jdbc.query(ASSIGNMENT+" WHERE technician_user_id=? ORDER BY reserved_at DESC,assignment_id LIMIT ? OFFSET ?",
                JdbcAssignmentStore::assignment,technician,size,offset);
    }
    @Override public List<Due> due(Instant now,int limit) {
        return jdbc.query("SELECT assignment_id,mission_id FROM app.mission_assignment WHERE state='RESERVED' AND expires_at<=? "
                        +"ORDER BY expires_at,assignment_id LIMIT ?",
                (row,index)->new Due(row.getObject(1,UUID.class),row.getObject(2,UUID.class)),ts(now),limit);
    }
    private void history(MissionApplication application,UUID actor,Instant now) {
        jdbc.update("INSERT INTO app.mission_application_history(application_id,sequence_number,state,financial_revision,actor_user_id,occurred_at) "
                        +"VALUES (?,?,?,?,?,?)",application.applicationId(),application.version(),application.state().name(),
                application.seenFinancialRevision(),actor,ts(now));
    }
    private static void updated(int count) { if(count!=1) { throw new AssignmentFailure(AssignmentFailure.Code.ASSIGNMENT_VERSION_STALE); } }
    private static String name(Enum<?> value) { return value==null?null:value.name(); }
    private static Timestamp ts(Instant value) { return Timestamp.from(value); }
    private static Instant instant(ResultSet r,String column) throws SQLException { var t=r.getTimestamp(column); return t==null?null:t.toInstant(); }
    private static MissionApplication application(ResultSet r,int i) throws SQLException {
        return new MissionApplication(r.getObject("application_id",UUID.class),r.getObject("account_id",UUID.class),r.getObject("mission_id",UUID.class),
                r.getObject("technician_user_id",UUID.class),MissionApplication.State.valueOf(r.getString("state")),
                r.getLong("seen_financial_revision"),r.getLong("version"),instant(r,"created_at"),instant(r,"updated_at"));
    }
    private static MissionAssignment assignment(ResultSet r,int i) throws SQLException {
        long accepted=r.getLong("accepted_financial_revision");
        Long acceptedRevision=r.wasNull()?null:accepted;
        return new MissionAssignment(r.getObject("assignment_id",UUID.class),r.getObject("account_id",UUID.class),r.getObject("mission_id",UUID.class),
                r.getObject("application_id",UUID.class),r.getObject("technician_user_id",UUID.class),
                MissionAssignment.State.valueOf(r.getString("state")),r.getLong("selected_financial_revision"),r.getObject("selected_by",UUID.class),
                instant(r,"reserved_at"),instant(r,"expires_at"),instant(r,"decided_at"),acceptedRevision,
                r.getBigDecimal("accepted_remuneration"),r.getBigDecimal("accepted_expenses"),r.getString("release_reason"),r.getLong("version"));
    }
}
