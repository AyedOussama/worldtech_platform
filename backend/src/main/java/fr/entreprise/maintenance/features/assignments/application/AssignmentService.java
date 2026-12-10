package fr.entreprise.maintenance.features.assignments.application;

import java.time.Clock;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import fr.entreprise.maintenance.features.assignments.domain.AssignmentFailure;
import fr.entreprise.maintenance.features.assignments.domain.AssignmentRules;
import fr.entreprise.maintenance.features.assignments.domain.AssignmentStore;
import fr.entreprise.maintenance.features.assignments.domain.MissionApplication;
import fr.entreprise.maintenance.features.assignments.domain.MissionAssignment;
import fr.entreprise.maintenance.features.audit.publicapi.SecurityAudit;
import fr.entreprise.maintenance.features.identity.publicapi.ActiveTechnician;
import fr.entreprise.maintenance.features.identity.publicapi.BusinessIdentity;
import fr.entreprise.maintenance.features.identity.publicapi.IdentitySession;
import fr.entreprise.maintenance.features.identity.publicapi.TechnicianEligibility;
import fr.entreprise.maintenance.features.missions.publicapi.MissionReservations;
import fr.entreprise.maintenance.features.missions.publicapi.MissionReservations.Reservable;
import fr.entreprise.maintenance.features.missions.publicapi.MissionReservations.Stage;
import fr.entreprise.maintenance.features.notifications.publicapi.BusinessEvents;
import fr.entreprise.maintenance.features.technicians.publicapi.TechnicianDirectory;
import fr.entreprise.maintenance.shared.idempotency.CommandFingerprint;
import fr.entreprise.maintenance.shared.idempotency.CommandReceipts;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Candidatures, sélection, confirmation, refus, expiration et libération.
 * Ordre de verrouillage constant : mission (module missions), puis affectation, puis candidatures.
 * Les reçus d'idempotence ne sont consultés qu'après autorisation et verrouillage de la mission.
 */
@Service
@Transactional
public class AssignmentService {
    public record AdminApplication(MissionApplication application, TechnicianDirectory.Candidate candidate) { }
    public record AdminAssignment(MissionAssignment assignment, TechnicianDirectory.Candidate candidate) { }
    public record Page<T>(List<T> items,long total,int page,int size) { }
    public record OwnApplication(MissionApplication application, MissionReservations.PublicMission mission) { }
    public record OwnAssignment(MissionAssignment assignment, MissionReservations.PublicMission mission) { }
    public record PendingApplication(MissionApplication application, MissionReservations.AdminMission mission, TechnicianDirectory.Candidate candidate) { }
    /** {@code total} : candidatures à examiner parmi celles lues ; {@code truncated} : la lecture a atteint sa borne. */
    public record PendingQueue(List<PendingApplication> items, long total, boolean truncated) { }
    /** Borne de lecture de la file transverse : au-delà, la page Missions reste la source détaillée. */
    static final int PENDING_SCAN=500;

    private final AssignmentStore store;
    private final MissionReservations missions;
    private final ActiveTechnician technicians;
    private final TechnicianEligibility eligibility;
    private final TechnicianDirectory directory;
    private final CommandReceipts receipts;
    private final SecurityAudit audit;
    private final BusinessEvents events;
    private final Clock clock;
    private final BusinessIdentity identity;
    public AssignmentService(AssignmentStore store,MissionReservations missions,ActiveTechnician technicians,TechnicianEligibility eligibility,
            TechnicianDirectory directory,CommandReceipts receipts,SecurityAudit audit,BusinessEvents events,Clock clock,BusinessIdentity identity) {
        this.identity=identity;
        this.store=store; this.missions=missions; this.technicians=technicians; this.eligibility=eligibility; this.directory=directory;
        this.receipts=receipts; this.audit=audit; this.events=events; this.clock=clock;
    }

    // ---- Technicien (MOBILE) ----

    public CommandReceipts.ResourceResult apply(IdentitySession actor,UUID missionId,Long seenRevision,String key) {
        technicians.require(actor);
        long seen=AssignmentRules.revision(seenRevision);
        var mission=visible(missions.lock(missionId));
        String operation="application-submit/"+missionId;
        String request=CommandFingerprint.of(Long.toString(seen));
        var replay=receipts.replayResource(actor.userId(),operation,key,request); if(replay.isPresent()) { return replay.get(); }
        Instant now=clock.instant();
        openForApplications(mission,now);
        if(seen!=mission.financialRevision()) { throw new AssignmentFailure(AssignmentFailure.Code.ASSIGNMENT_TERMS_CHANGED); }
        var existing=store.lockApplicationOf(missionId,actor.userId());
        MissionApplication application;
        if(existing.isPresent()) {
            if(!existing.get().resubmittable()) { throw AssignmentFailure.conflict(); }
            application=store.changeApplication(existing.get(),MissionApplication.State.SUBMITTED,seen,actor.userId(),now);
        } else {
            application=store.createApplication(mission.accountId(),missionId,actor.userId(),seen,now);
        }
        applicationChanged(mission,application,actor.userId(),BusinessEvents.Kind.APPLICATION_SUBMITTED,now);
        return receipts.recordResource(actor.userId(),operation,key,request,application.applicationId(),application.version(),application.state().name());
    }

    public CommandReceipts.ResourceResult withdraw(IdentitySession actor,UUID missionId,String key) {
        technicians.require(actor);
        var mission=visible(missions.lock(missionId));
        String operation="application-withdraw/"+missionId;
        String request=CommandFingerprint.of("withdraw");
        var replay=receipts.replayResource(actor.userId(),operation,key,request); if(replay.isPresent()) { return replay.get(); }
        var current=store.lockApplicationOf(missionId,actor.userId())
                .orElseThrow(()->new AssignmentFailure(AssignmentFailure.Code.APPLICATION_NOT_FOUND));
        // Une candidature sélectionnée se refuse par l'affectation, pas par un retrait.
        if(current.state()!=MissionApplication.State.SUBMITTED) { throw AssignmentFailure.conflict(); }
        Instant now=clock.instant();
        var application=store.changeApplication(current,MissionApplication.State.WITHDRAWN,current.seenFinancialRevision(),actor.userId(),now);
        applicationChanged(mission,application,actor.userId(),BusinessEvents.Kind.APPLICATION_WITHDRAWN,now);
        return receipts.recordResource(actor.userId(),operation,key,request,application.applicationId(),application.version(),application.state().name());
    }

    public CommandReceipts.ResourceResult confirm(IdentitySession actor,UUID assignmentId,Long financialRevision,String key) {
        technicians.require(actor);
        long revision=AssignmentRules.revision(financialRevision);
        var locked=lockOwned(actor,assignmentId);
        String operation="assignment-confirm/"+assignmentId;
        String request=CommandFingerprint.of(Long.toString(revision));
        var replay=receipts.replayResource(actor.userId(),operation,key,request); if(replay.isPresent()) { return replay.get(); }
        Instant now=clock.instant();
        var assignment=locked.assignment();
        if(assignment.state()!=MissionAssignment.State.RESERVED) { throw AssignmentFailure.conflict(); }
        // Contrôle à l'instant de la commande : la tâche d'expiration n'a pas besoin d'être passée.
        if(assignment.due(now)) { throw new AssignmentFailure(AssignmentFailure.Code.ASSIGNMENT_EXPIRED); }
        var mission=locked.mission();
        if(mission.stage()!=Stage.AWAITING_CONFIRMATION) { throw AssignmentFailure.conflict(); }
        var terms=missions.currentTerms(mission);
        if(revision!=terms.revision()) { throw new AssignmentFailure(AssignmentFailure.Code.ASSIGNMENT_TERMS_CHANGED); }
        missions.confirm(mission,now);
        var confirmed=store.confirm(assignment,terms.revision(),terms.remuneration(),terms.expenses(),now);
        store.markOthersNotSelected(mission.missionId(),assignment.applicationId(),actor.userId(),now);
        assignmentChanged(mission,confirmed,actor.userId(),BusinessEvents.Kind.ASSIGNMENT_CONFIRMED,now);
        return receipts.recordResource(actor.userId(),operation,key,request,confirmed.assignmentId(),confirmed.version(),confirmed.state().name());
    }

    public CommandReceipts.ResourceResult decline(IdentitySession actor,UUID assignmentId,String key) {
        technicians.require(actor);
        var locked=lockOwned(actor,assignmentId);
        String operation="assignment-decline/"+assignmentId;
        String request=CommandFingerprint.of("decline");
        var replay=receipts.replayResource(actor.userId(),operation,key,request); if(replay.isPresent()) { return replay.get(); }
        Instant now=clock.instant();
        var assignment=locked.assignment();
        if(assignment.state()!=MissionAssignment.State.RESERVED) { throw AssignmentFailure.conflict(); }
        if(assignment.due(now)) { throw new AssignmentFailure(AssignmentFailure.Code.ASSIGNMENT_EXPIRED); }
        var declined=store.decide(assignment,MissionAssignment.State.DECLINED,now);
        notSelected(assignment,actor.userId(),now);
        var mission=missions.reopen(locked.mission(),actor.userId(),now);
        assignmentChanged(mission,declined,actor.userId(),BusinessEvents.Kind.ASSIGNMENT_DECLINED,now);
        return receipts.recordResource(actor.userId(),operation,key,request,declined.assignmentId(),declined.version(),declined.state().name());
    }

    @Transactional(readOnly=true)
    public List<OwnApplication> ownApplications(IdentitySession actor,int page,int size) {
        technicians.require(actor); AssignmentRules.bounds(page,size);
        var items=store.technicianApplications(actor.userId(),page*size,size);
        var projections=missions.publicMissions(items.stream().map(MissionApplication::missionId).distinct().toList());
        return items.stream().map(a->new OwnApplication(a,projections.get(a.missionId()))).toList();
    }

    @Transactional(readOnly=true)
    public List<OwnAssignment> ownAssignments(IdentitySession actor,int page,int size) {
        technicians.require(actor); AssignmentRules.bounds(page,size);
        var items=store.technicianAssignments(actor.userId(),page*size,size);
        var projections=missions.publicMissions(items.stream().map(MissionAssignment::missionId).distinct().toList());
        return items.stream().map(a->new OwnAssignment(a,projections.get(a.missionId()))).toList();
    }

    // ---- Administration (WEB, MFA récente contrôlée par AssetAccess) ----

    public CommandReceipts.ResourceResult select(IdentitySession actor,UUID account,UUID site,UUID missionId,UUID applicationId,
            long expected,Integer confirmationHours,String key) {
        var mission=missions.lockForAdministrator(actor,account,site,missionId);
        var delay=AssignmentRules.confirmationDelay(confirmationHours);
        String operation="assignment-select/"+missionId;
        String request=CommandFingerprint.of(Long.toString(expected),applicationId.toString(),Long.toString(delay.toHours()));
        var replay=receipts.replayResource(actor.userId(),operation,key,request); if(replay.isPresent()) { return replay.get(); }
        if(mission.version()!=expected) { throw new AssignmentFailure(AssignmentFailure.Code.ASSIGNMENT_VERSION_STALE); }
        Instant now=clock.instant();
        mission=expireIfDue(mission,now);
        if(mission.stage()!=Stage.PUBLISHED || !mission.windowStart().isAfter(now)) { throw AssignmentFailure.conflict(); }
        var terms=missions.currentTerms(mission);
        var application=store.lockApplication(missionId,applicationId);
        if(application.state()!=MissionApplication.State.SUBMITTED) { throw AssignmentFailure.conflict(); }
        if(!eligibility.eligible(application.technicianUserId())) { throw new AssignmentFailure(AssignmentFailure.Code.TECHNICIAN_NOT_ELIGIBLE); }
        Instant expires=AssignmentRules.expiry(now,delay,mission.windowStart());
        var reserved=missions.reserve(mission,now);
        var selected=store.changeApplication(application,MissionApplication.State.SELECTED,application.seenFinancialRevision(),actor.userId(),now);
        var assignment=store.createAssignment(selected,terms.revision(),actor.userId(),now,expires);
        assignmentChanged(reserved,assignment,actor.userId(),BusinessEvents.Kind.ASSIGNMENT_RESERVED,now);
        return receipts.recordResource(actor.userId(),operation,key,request,assignment.assignmentId(),reserved.version(),assignment.state().name());
    }

    public CommandReceipts.ResourceResult release(IdentitySession actor,UUID account,UUID site,UUID missionId,UUID assignmentId,
            long expected,String reason,String key) {
        var mission=missions.lockForAdministrator(actor,account,site,missionId);
        String motive=AssignmentRules.reason(reason);
        String operation="assignment-release/"+assignmentId;
        String request=CommandFingerprint.of(Long.toString(expected),motive);
        var replay=receipts.replayResource(actor.userId(),operation,key,request); if(replay.isPresent()) { return replay.get(); }
        if(mission.version()!=expected) { throw new AssignmentFailure(AssignmentFailure.Code.ASSIGNMENT_VERSION_STALE); }
        var assignment=store.lockAssignment(assignmentId);
        if(!assignment.missionId().equals(missionId)) { throw new AssignmentFailure(AssignmentFailure.Code.ASSIGNMENT_NOT_FOUND); }
        if(!assignment.active()) { throw AssignmentFailure.conflict(); }
        Instant now=clock.instant();
        var released=store.release(assignment,actor.userId(),motive,now);
        notSelected(assignment,actor.userId(),now);
        var reopened=missions.reopen(mission,actor.userId(),now);
        assignmentChanged(reopened,released,actor.userId(),BusinessEvents.Kind.ASSIGNMENT_RELEASED,now);
        return receipts.recordResource(actor.userId(),operation,key,request,released.assignmentId(),reopened.version(),released.state().name());
    }

    @Transactional // l'autorisation administrateur verrouille le compte (FOR UPDATE)
    public Page<AdminApplication> applications(IdentitySession actor,UUID account,UUID site,UUID missionId,MissionApplication.State state,int page,int size) {
        AssignmentRules.bounds(page,size);
        missions.readForAdministrator(actor,account,site,missionId);
        var items=store.applications(missionId,state,page*size,size);
        var candidates=directory.candidates(items.stream().map(MissionApplication::technicianUserId).distinct().toList());
        return new Page<>(items.stream().map(a->new AdminApplication(a,candidates.get(a.technicianUserId()))).toList(),
                store.countApplications(missionId,state),page,size);
    }

    @Transactional
    public Page<AdminAssignment> assignments(IdentitySession actor,UUID account,UUID site,UUID missionId,int page,int size) {
        AssignmentRules.bounds(page,size);
        missions.readForAdministrator(actor,account,site,missionId);
        var items=store.assignments(missionId,page*size,size);
        Map<UUID,TechnicianDirectory.Candidate> candidates=directory.candidates(items.stream().map(MissionAssignment::technicianUserId).distinct().toList());
        return new Page<>(items.stream().map(a->new AdminAssignment(a,candidates.get(a.technicianUserId()))).toList(),
                store.countAssignments(missionId),page,size);
    }

    /**
     * File transverse ADMIN : candidatures SUBMITTED sur une mission encore attribuable (PUBLISHED, fenêtre non commencée),
     * les plus récentes d'abord. Une candidature sur une mission réservée, planifiée ou expirée n'appelle pas de décision.
     */
    @Transactional // le contrôle ADMIN exige une transaction ouverte
    public PendingQueue pendingApplications(IdentitySession actor,int size) {
        identity.checkAdministrator(actor);
        AssignmentRules.bounds(0,size);
        var submitted=store.submittedApplications(PENDING_SCAN+1);
        boolean truncated=submitted.size()>PENDING_SCAN;
        if(truncated) { submitted=submitted.subList(0,PENDING_SCAN); }
        var byMission=missions.adminMissions(submitted.stream().map(MissionApplication::missionId).distinct().toList());
        Instant now=clock.instant();
        var actionable=submitted.stream().filter(a->{
            var m=byMission.get(a.missionId());
            return m!=null && m.stage()==Stage.PUBLISHED && m.windowStart().isAfter(now);
        }).toList();
        var page=actionable.subList(0,Math.min(size,actionable.size()));
        var candidates=directory.candidates(page.stream().map(MissionApplication::technicianUserId).distinct().toList());
        return new PendingQueue(page.stream().map(a->new PendingApplication(a,byMission.get(a.missionId()),candidates.get(a.technicianUserId()))).toList(),
                actionable.size(),truncated);
    }

    // ---- Expiration (tâche planifiée et contrôle paresseux) ----

    /** Expire une réservation échue, si elle l'est encore une fois les verrous pris. Retourne vrai si elle a expiré. */
    public boolean expire(UUID missionId,UUID assignmentId) {
        var mission=missions.lock(missionId);
        var assignment=store.lockAssignment(assignmentId);
        Instant now=clock.instant();
        if(!assignment.missionId().equals(missionId) || !assignment.due(now) || mission.stage()!=Stage.AWAITING_CONFIRMATION) { return false; }
        expireLocked(mission,assignment,now);
        return true;
    }

    private Reservable expireIfDue(Reservable mission,Instant now) {
        if(mission.stage()!=Stage.AWAITING_CONFIRMATION) { return mission; }
        var active=store.lockActive(mission.missionId());
        if(active.isEmpty() || !active.get().due(now)) { return mission; }
        return expireLocked(mission,active.get(),now);
    }

    private Reservable expireLocked(Reservable mission,MissionAssignment assignment,Instant now) {
        UUID actor=assignment.selectedBy();
        var expired=store.decide(assignment,MissionAssignment.State.EXPIRED,now);
        notSelected(assignment,actor,now);
        var reopened=missions.reopen(mission,actor,now);
        assignmentChanged(reopened,expired,actor,BusinessEvents.Kind.ASSIGNMENT_EXPIRED,now);
        return reopened;
    }

    private void notSelected(MissionAssignment assignment,UUID actor,Instant now) {
        var application=store.lockApplication(assignment.missionId(),assignment.applicationId());
        if(application.state()==MissionApplication.State.SELECTED) {
            store.changeApplication(application,MissionApplication.State.NOT_SELECTED,application.seenFinancialRevision(),actor,now);
        }
    }

    private record Locked(Reservable mission, MissionAssignment assignment) { }
    /** Mission d'abord, puis affectation ; une affectation d'un autre technicien est introuvable pour lui. */
    private Locked lockOwned(IdentitySession actor,UUID assignmentId) {
        UUID missionId=store.missionOf(assignmentId).orElseThrow(()->new AssignmentFailure(AssignmentFailure.Code.ASSIGNMENT_NOT_FOUND));
        var mission=missions.lock(missionId);
        var assignment=store.lockAssignment(assignmentId);
        if(!assignment.technicianUserId().equals(actor.userId())) { throw new AssignmentFailure(AssignmentFailure.Code.ASSIGNMENT_NOT_FOUND); }
        return new Locked(mission,assignment);
    }
    /** Un brouillon n'existe pas pour un technicien. */
    private static Reservable visible(Reservable mission) {
        if(mission.stage()==Stage.DRAFT) { throw new AssignmentFailure(AssignmentFailure.Code.MISSION_UNAVAILABLE); }
        return mission;
    }
    private static void openForApplications(Reservable mission,Instant now) {
        if(mission.stage()!=Stage.PUBLISHED || !mission.windowStart().isAfter(now)) { throw AssignmentFailure.conflict(); }
    }
    private void applicationChanged(Reservable mission,MissionApplication application,UUID actor,BusinessEvents.Kind kind,Instant now) {
        audit.record(SecurityAudit.Action.MISSION_APPLICATION_CHANGED,actor,application.applicationId());
        events.append(kind,mission.accountId(),mission.siteId(),application.applicationId(),application.version(),actor,now);
    }
    private void assignmentChanged(Reservable mission,MissionAssignment assignment,UUID actor,BusinessEvents.Kind kind,Instant now) {
        audit.record(SecurityAudit.Action.MISSION_ASSIGNMENT_CHANGED,actor,assignment.assignmentId());
        events.append(kind,mission.accountId(),mission.siteId(),assignment.assignmentId(),assignment.version(),actor,now);
    }
}
