package fr.entreprise.maintenance.features.assignments.api;

import java.util.UUID;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import fr.entreprise.maintenance.features.assignments.application.AssignmentService;
import fr.entreprise.maintenance.features.assignments.domain.AssignmentFailure;
import fr.entreprise.maintenance.features.assignments.domain.MissionApplication;
import fr.entreprise.maintenance.features.identity.publicapi.IdentitySession;
import fr.entreprise.maintenance.shared.idempotency.CommandReceipts;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Sélection et libération ADMIN. If-Match porte la version de la MISSION ; la réponse renvoie sa nouvelle version en ETag. */
@RestController
public class AdminAssignmentController {
    public static final String MISSION="/api/web/v1/admin/client-accounts/{accountId}/sites/{siteId}/missions/{missionId}";
    /** File transverse des candidatures à examiner (tableau de bord ADMIN). */
    public static final String PENDING="/api/web/v1/admin/mission-applications/pending";
    private final AssignmentService assignments;
    public AdminAssignmentController(AssignmentService assignments) { this.assignments=assignments; }

    @GetMapping(MISSION+"/applications")
    public ResponseEntity<AssignmentViews.AdminApplicationPage> applications(@AuthenticationPrincipal IdentitySession actor,@PathVariable UUID accountId,
            @PathVariable UUID siteId,@PathVariable UUID missionId,@RequestParam(required=false) MissionApplication.State state,
            @RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size) {
        var p=assignments.applications(actor,accountId,siteId,missionId,state,page,size);
        return noStore(new AssignmentViews.AdminApplicationPage(p.items().stream().map(i->new AssignmentViews.AdminApplicationView(
                i.application().applicationId(),AssignmentViews.candidate(i.candidate(),i.application().technicianUserId()),i.application().state(),
                i.application().seenFinancialRevision(),i.application().version(),i.application().createdAt(),i.application().updatedAt())).toList(),
                p.total(),p.page(),p.size()));
    }
    @GetMapping(PENDING)
    public ResponseEntity<AssignmentViews.PendingApplicationPage> pending(@AuthenticationPrincipal IdentitySession actor,
            @RequestParam(defaultValue="20") int size) {
        var queue=assignments.pendingApplications(actor,size);
        return noStore(new AssignmentViews.PendingApplicationPage(queue.items().stream().map(i->{
            var m=i.mission(); var a=i.application();
            return new AssignmentViews.PendingApplicationView(a.applicationId(),AssignmentViews.candidate(i.candidate(),a.technicianUserId()),
                    a.seenFinancialRevision(),a.createdAt(),new AssignmentViews.PendingMissionView(m.missionId(),m.accountId(),m.siteId(),m.title(),
                    m.publicLabel(),m.windowStart(),m.windowEnd(),m.financialRevision()));
        }).toList(),queue.total(),queue.truncated()));
    }
    @PostMapping(MISSION+"/applications/{applicationId}/select")
    public ResponseEntity<AssignmentViews.CommandView> select(@AuthenticationPrincipal IdentitySession actor,@PathVariable UUID accountId,
            @PathVariable UUID siteId,@PathVariable UUID missionId,@PathVariable UUID applicationId,@RequestHeader("If-Match") String expected,
            @RequestHeader("Idempotency-Key") String key,@Valid @RequestBody SelectBody body) {
        return command(assignments.select(actor,accountId,siteId,missionId,applicationId,version(expected),body.confirmationHours(),key));
    }
    @GetMapping(MISSION+"/assignments")
    public ResponseEntity<AssignmentViews.AdminAssignmentPage> history(@AuthenticationPrincipal IdentitySession actor,@PathVariable UUID accountId,
            @PathVariable UUID siteId,@PathVariable UUID missionId,@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size) {
        var p=assignments.assignments(actor,accountId,siteId,missionId,page,size);
        return noStore(new AssignmentViews.AdminAssignmentPage(p.items().stream().map(i->{
            var a=i.assignment();
            return new AssignmentViews.AdminAssignmentView(a.assignmentId(),a.applicationId(),AssignmentViews.candidate(i.candidate(),a.technicianUserId()),
                    a.state(),a.selectedFinancialRevision(),a.reservedAt(),a.expiresAt(),a.decidedAt(),AssignmentViews.accepted(a),a.releaseReason(),a.version());
        }).toList(),p.total(),p.page(),p.size()));
    }
    @PostMapping(MISSION+"/assignments/{assignmentId}/release")
    public ResponseEntity<AssignmentViews.CommandView> release(@AuthenticationPrincipal IdentitySession actor,@PathVariable UUID accountId,
            @PathVariable UUID siteId,@PathVariable UUID missionId,@PathVariable UUID assignmentId,@RequestHeader("If-Match") String expected,
            @RequestHeader("Idempotency-Key") String key,@Valid @RequestBody ReleaseBody body) {
        return command(assignments.release(actor,accountId,siteId,missionId,assignmentId,version(expected),body.reason(),key));
    }

    private static ResponseEntity<AssignmentViews.CommandView> command(CommandReceipts.ResourceResult r) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).eTag("\""+r.version()+"\"").body(AssignmentViews.command(r));
    }
    private static <T> ResponseEntity<T> noStore(T value) { return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(value); }
    private static long version(String input) {
        if(input==null || !input.matches("\"[0-9]{1,18}\"")) { throw AssignmentFailure.invalid(); }
        return Long.parseLong(input.substring(1,input.length()-1));
    }
    public record SelectBody(Integer confirmationHours) { }
    public record ReleaseBody(@NotNull @Size(max=2000) String reason) {
        @Override public String toString() { return "ReleaseBody[redacted]"; }
    }
}
