package fr.entreprise.maintenance.features.technicians.domain;

import java.time.Instant;
import java.util.UUID;

public record TechnicianDossier(UUID dossierId, UUID userId, State state, TechnicianProfile profile, TechnicianCv cv, long version, Instant createdAt) {
    public enum State { DRAFT, SUBMITTED, NEEDS_INFORMATION, APPROVED, REJECTED }
    public enum Decision { APPROVED, NEEDS_INFORMATION, REJECTED }
    public void expect(long expected) { if (version!=expected) { throw new TechnicianFailure(TechnicianFailure.Code.TECHNICIAN_VERSION_STALE); } }
    public void editable() {
        if (state!=State.DRAFT && state!=State.NEEDS_INFORMATION) { throw new TechnicianFailure(TechnicianFailure.Code.TECHNICIAN_STATE_CONFLICT); }
    }
    public void submittable() { editable(); profile.requireComplete(); requireCv(); }
    public void decidable(Decision decision) {
        if (state!=State.SUBMITTED) { throw new TechnicianFailure(TechnicianFailure.Code.TECHNICIAN_STATE_CONFLICT); }
        profile.requireComplete();
        requireCv();
    }
    private void requireCv() {
        if (cv==null) { throw new TechnicianFailure(TechnicianFailure.Code.TECHNICIAN_PROFILE_INCOMPLETE); }
    }
    public static String reason(String value) {
        if (value==null || value.isBlank() || value.length()>1000 || value.chars().anyMatch(Character::isISOControl)) {
            throw new TechnicianFailure(TechnicianFailure.Code.INVALID_TECHNICIAN_INPUT);
        }
        return value.strip();
    }
    @Override public String toString() { return "TechnicianDossier[redacted]"; }
}
