package fr.entreprise.maintenance.features.assignments.domain;

public final class AssignmentFailure extends RuntimeException {
    public enum Code { INVALID_ASSIGNMENT_INPUT, MISSION_UNAVAILABLE, APPLICATION_NOT_FOUND, ASSIGNMENT_NOT_FOUND,
        ASSIGNMENT_STATE_CONFLICT, ASSIGNMENT_TERMS_CHANGED, ASSIGNMENT_EXPIRED, TECHNICIAN_NOT_ELIGIBLE, ASSIGNMENT_VERSION_STALE }
    private final Code code;
    public AssignmentFailure(Code code) { super("Assignment command refused."); this.code=code; }
    public Code code() { return code; }
    public static AssignmentFailure invalid() { return new AssignmentFailure(Code.INVALID_ASSIGNMENT_INPUT); }
    public static AssignmentFailure conflict() { return new AssignmentFailure(Code.ASSIGNMENT_STATE_CONFLICT); }
}
