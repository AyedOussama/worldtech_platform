package fr.entreprise.maintenance.features.assignments.api;

import java.util.UUID;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import fr.entreprise.maintenance.features.assignments.application.AssignmentService;
import fr.entreprise.maintenance.features.assignments.domain.MissionAssignment;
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

/** Canal MOBILE du technicien : candidature liée aux conditions vues, confirmation en ligne sur la révision courante. */
@RestController
public class TechnicianAssignmentController {
    private static final String ROOT="/api/mobile/v1/technician";
    private final AssignmentService assignments;
    public TechnicianAssignmentController(AssignmentService assignments) { this.assignments=assignments; }

    @PostMapping(ROOT+"/missions/{missionId}/applications")
    public ResponseEntity<AssignmentViews.CommandView> apply(@AuthenticationPrincipal IdentitySession actor,@PathVariable UUID missionId,
            @RequestHeader("Idempotency-Key") String key,@Valid @RequestBody RevisionBody body) {
        return command(assignments.apply(actor,missionId,body.financialRevision(),key));
    }
    @PostMapping(ROOT+"/missions/{missionId}/applications/withdraw")
    public ResponseEntity<AssignmentViews.CommandView> withdraw(@AuthenticationPrincipal IdentitySession actor,@PathVariable UUID missionId,
            @RequestHeader("Idempotency-Key") String key) {
        return command(assignments.withdraw(actor,missionId,key));
    }
    @GetMapping(ROOT+"/applications")
    public ResponseEntity<AssignmentViews.OwnPage<AssignmentViews.OwnApplicationView>> applications(@AuthenticationPrincipal IdentitySession actor,
            @RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size) {
        var items=assignments.ownApplications(actor,page,size).stream().map(i->new AssignmentViews.OwnApplicationView(
                i.application().applicationId(),i.application().state(),i.application().seenFinancialRevision(),i.application().createdAt(),
                i.application().updatedAt(),AssignmentViews.mission(i.mission()),i.mission()==null?null:AssignmentViews.terms(i.mission().currentTerms()))).toList();
        return noStore(new AssignmentViews.OwnPage<>(items,page,size));
    }
    @GetMapping(ROOT+"/assignments")
    public ResponseEntity<AssignmentViews.OwnPage<AssignmentViews.OwnAssignmentView>> assignments(@AuthenticationPrincipal IdentitySession actor,
            @RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size) {
        var items=assignments.ownAssignments(actor,page,size).stream().map(i->{
            var a=i.assignment();
            // Les conditions courantes ne servent qu'à confirmer une réservation en cours.
            var current=a.state()==MissionAssignment.State.RESERVED && i.mission()!=null?AssignmentViews.terms(i.mission().currentTerms()):null;
            return new AssignmentViews.OwnAssignmentView(a.assignmentId(),a.state(),a.reservedAt(),a.expiresAt(),a.decidedAt(),
                    AssignmentViews.mission(i.mission()),current,AssignmentViews.accepted(a));
        }).toList();
        return noStore(new AssignmentViews.OwnPage<>(items,page,size));
    }
    @PostMapping(ROOT+"/assignments/{assignmentId}/confirm")
    public ResponseEntity<AssignmentViews.CommandView> confirm(@AuthenticationPrincipal IdentitySession actor,@PathVariable UUID assignmentId,
            @RequestHeader("Idempotency-Key") String key,@Valid @RequestBody RevisionBody body) {
        return command(assignments.confirm(actor,assignmentId,body.financialRevision(),key));
    }
    @PostMapping(ROOT+"/assignments/{assignmentId}/decline")
    public ResponseEntity<AssignmentViews.CommandView> decline(@AuthenticationPrincipal IdentitySession actor,@PathVariable UUID assignmentId,
            @RequestHeader("Idempotency-Key") String key) {
        return command(assignments.decline(actor,assignmentId,key));
    }

    private static ResponseEntity<AssignmentViews.CommandView> command(CommandReceipts.ResourceResult r) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(AssignmentViews.command(r));
    }
    private static <T> ResponseEntity<T> noStore(T value) { return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(value); }
    public record RevisionBody(@NotNull Long financialRevision) { }
}
