package fr.entreprise.maintenance.features.assignments.domain;

import java.time.Instant;
import java.util.UUID;

/** Une candidature logique par couple mission/technicien ; elle ne vaut jamais affectation. */
public record MissionApplication(UUID applicationId, UUID accountId, UUID missionId, UUID technicianUserId, State state,
        long seenFinancialRevision, long version, Instant createdAt, Instant updatedAt) {
    public enum State { SUBMITTED, WITHDRAWN, SELECTED, NOT_SELECTED }
    public MissionApplication {
        if(applicationId==null || accountId==null || missionId==null || technicianUserId==null || state==null
                || seenFinancialRevision<0 || version<0 || createdAt==null || updatedAt==null) { throw AssignmentFailure.invalid(); }
    }
    /** Retirée ou non retenue : le technicien peut candidater de nouveau tant que la mission est publiée. */
    public boolean resubmittable() { return state==State.WITHDRAWN || state==State.NOT_SELECTED; }
}
