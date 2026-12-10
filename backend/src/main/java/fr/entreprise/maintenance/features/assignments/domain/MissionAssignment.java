package fr.entreprise.maintenance.features.assignments.domain;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/** Réservation puis confirmation d'un technicien ; au plus une RESERVED ou CONFIRMED par mission (index unique partiel). */
public record MissionAssignment(UUID assignmentId, UUID accountId, UUID missionId, UUID applicationId, UUID technicianUserId, State state,
        long selectedFinancialRevision, UUID selectedBy, Instant reservedAt, Instant expiresAt, Instant decidedAt,
        Long acceptedFinancialRevision, BigDecimal acceptedRemuneration, BigDecimal acceptedExpenses, String releaseReason, long version) {
    public enum State { RESERVED, CONFIRMED, DECLINED, EXPIRED, RELEASED }
    public MissionAssignment {
        if(assignmentId==null || accountId==null || missionId==null || applicationId==null || technicianUserId==null || state==null
                || selectedFinancialRevision<0 || selectedBy==null || reservedAt==null || expiresAt==null || version<0) { throw AssignmentFailure.invalid(); }
    }
    public boolean active() { return state==State.RESERVED || state==State.CONFIRMED; }
    /** Échéance atteinte : la confirmation n'est plus possible, même si la tâche d'expiration n'est pas encore passée. */
    public boolean due(Instant now) { return state==State.RESERVED && !expiresAt.isAfter(now); }
    @Override public String toString() { return "MissionAssignment[redacted]"; }
}
