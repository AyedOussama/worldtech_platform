package fr.entreprise.maintenance.features.assignments.api;

import jakarta.servlet.http.HttpServletRequest;
import fr.entreprise.maintenance.features.assignments.domain.AssignmentFailure;
import fr.entreprise.maintenance.shared.http.ApiProblems;
import org.springframework.core.annotation.Order;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

@RestControllerAdvice
@Order(-10)
public class AssignmentErrors {
    private final ApiProblems problems;
    public AssignmentErrors(ApiProblems problems) { this.problems=problems; }
    @ExceptionHandler(AssignmentFailure.class)
    public ResponseEntity<Object> rejected(AssignmentFailure failure,HttpServletRequest request) {
        int status=switch(failure.code()) {
            case INVALID_ASSIGNMENT_INPUT -> 400;
            case MISSION_UNAVAILABLE, APPLICATION_NOT_FOUND, ASSIGNMENT_NOT_FOUND -> 404;
            case ASSIGNMENT_STATE_CONFLICT, ASSIGNMENT_TERMS_CHANGED, ASSIGNMENT_EXPIRED, TECHNICIAN_NOT_ELIGIBLE -> 409;
            case ASSIGNMENT_VERSION_STALE -> 412;
        };
        var problem=problems.create(status,request); problem.setProperty("code",failure.code().name());
        return ResponseEntity.status(status).headers(problems.headers(request)).body(problem);
    }
}
