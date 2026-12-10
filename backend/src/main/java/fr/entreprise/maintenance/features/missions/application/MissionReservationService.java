package fr.entreprise.maintenance.features.missions.application;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import fr.entreprise.maintenance.features.assets.publicapi.AssetAccess;
import fr.entreprise.maintenance.features.audit.publicapi.SecurityAudit;
import fr.entreprise.maintenance.features.identity.publicapi.IdentitySession;
import fr.entreprise.maintenance.features.missions.domain.Mission;
import fr.entreprise.maintenance.features.missions.domain.MissionFailure;
import fr.entreprise.maintenance.features.missions.domain.MissionStore;
import fr.entreprise.maintenance.features.missions.publicapi.MissionReservations;
import fr.entreprise.maintenance.features.notifications.publicapi.BusinessEvents;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

@Service
@Transactional(propagation=Propagation.MANDATORY)
public class MissionReservationService implements MissionReservations {
    private final MissionStore store;
    private final AssetAccess assets;
    private final SecurityAudit audit;
    private final BusinessEvents events;
    public MissionReservationService(MissionStore store,AssetAccess assets,SecurityAudit audit,BusinessEvents events) {
        this.store=store; this.assets=assets; this.audit=audit; this.events=events;
    }
    @Override public Reservable lock(UUID missionId) { return view(store.lockById(missionId)); }
    @Override public Reservable lockForAdministrator(IdentitySession actor,UUID account,UUID site,UUID missionId) {
        assets.authorizeSite(actor,account,site,true);
        return view(store.lock(account,site,missionId));
    }
    @Override public Reservable readForAdministrator(IdentitySession actor,UUID account,UUID site,UUID missionId) {
        assets.authorizeSite(actor,account,site,true);
        return view(store.find(account,site,missionId));
    }
    @Override public Terms currentTerms(Reservable mission) {
        if(mission.financialRevision()<0) { throw MissionFailure.conflict(); }
        var revision=store.currentFinancial(mission.accountId(),mission.siteId(),mission.missionId()).orElseThrow(MissionFailure::conflict);
        if(revision.number()!=mission.financialRevision()) { throw MissionFailure.conflict(); }
        return new Terms(revision.number(),revision.remuneration(),revision.expenses());
    }
    @Override public Reservable reserve(Reservable current,Instant now) {
        return change(current,Stage.PUBLISHED,Mission.State.AWAITING_CONFIRMATION,now);
    }
    @Override public Reservable confirm(Reservable current,Instant now) {
        return change(current,Stage.AWAITING_CONFIRMATION,Mission.State.PLANNED,now);
    }
    @Override public Reservable reopen(Reservable current,UUID actor,Instant now) {
        if(current.stage()!=Stage.AWAITING_CONFIRMATION && current.stage()!=Stage.PLANNED) { throw MissionFailure.conflict(); }
        var target=current.windowStart().isAfter(now)?Mission.State.PUBLISHED:Mission.State.EXPIRED;
        var changed=change(current,current.stage(),target,now);
        if(target==Mission.State.EXPIRED) {
            audit.record(SecurityAudit.Action.MISSION_CHANGED,actor,changed.missionId());
            events.append(BusinessEvents.Kind.MISSION_EXPIRED,changed.accountId(),changed.siteId(),changed.missionId(),changed.version(),actor,now);
        }
        return changed;
    }
    @Override public Map<UUID,PublicMission> publicMissions(List<UUID> ids) {
        var result=new LinkedHashMap<UUID,PublicMission>();
        for(var m:store.byIds(ids)) {
            var terms=m.financialRevision()<0?null:store.currentFinancial(m.accountId(),m.siteId(),m.missionId())
                    .map(f->new Terms(f.number(),f.remuneration(),f.expenses())).orElse(null);
            result.put(m.missionId(),new PublicMission(m.missionId(),m.title(),m.publicSummary(),m.skills(),m.windowStart(),m.windowEnd(),
                    m.publicLatitude(),m.publicLongitude(),m.publicLabel(),Stage.valueOf(m.state().name()),terms));
        }
        return result;
    }
    @Override public Map<UUID,AdminMission> adminMissions(List<UUID> ids) {
        var result=new LinkedHashMap<UUID,AdminMission>();
        for(var m:store.byIds(ids)) {
            result.put(m.missionId(),new AdminMission(m.missionId(),m.accountId(),m.siteId(),m.title(),m.publicLabel(),
                    Stage.valueOf(m.state().name()),m.windowStart(),m.windowEnd(),m.financialRevision()));
        }
        return result;
    }
    private Reservable change(Reservable current,Stage expected,Mission.State target,Instant now) {
        if(current.stage()!=expected) { throw MissionFailure.conflict(); }
        var mission=store.lock(current.accountId(),current.siteId(),current.missionId());
        if(mission.version()!=current.version()) { throw new MissionFailure(MissionFailure.Code.MISSION_VERSION_STALE); }
        return view(store.changeState(mission,target,now));
    }
    private static Reservable view(Mission m) {
        return new Reservable(m.missionId(),m.accountId(),m.siteId(),Stage.valueOf(m.state().name()),m.financialRevision(),m.version(),
                m.windowStart(),m.windowEnd());
    }
}
