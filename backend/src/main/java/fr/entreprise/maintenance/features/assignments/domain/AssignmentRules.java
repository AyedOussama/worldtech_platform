package fr.entreprise.maintenance.features.assignments.domain;

import java.time.Duration;
import java.time.Instant;

/** Règles arbitrées le 09/12/2026 : délai de confirmation 24 h par défaut, 1 à 72 h, borné par le début de la fenêtre. */
public final class AssignmentRules {
    public static final int DEFAULT_CONFIRMATION_HOURS=24;
    public static final int MIN_CONFIRMATION_HOURS=1;
    public static final int MAX_CONFIRMATION_HOURS=72;
    private AssignmentRules() { }
    public static Duration confirmationDelay(Integer hours) {
        int value=hours==null?DEFAULT_CONFIRMATION_HOURS:hours;
        if(value<MIN_CONFIRMATION_HOURS || value>MAX_CONFIRMATION_HOURS) { throw AssignmentFailure.invalid(); }
        return Duration.ofHours(value);
    }
    /** La réservation expire au plus tard au début de l'intervention. */
    public static Instant expiry(Instant now,Duration delay,Instant windowStart) {
        if(now==null || delay==null || windowStart==null) { throw AssignmentFailure.invalid(); }
        Instant requested=now.plus(delay);
        Instant expires=requested.isBefore(windowStart)?requested:windowStart;
        if(!expires.isAfter(now)) { throw AssignmentFailure.conflict(); }
        return expires;
    }
    public static String reason(String value) {
        if(value==null || value.isBlank() || value.length()>2000
                || value.chars().anyMatch(c->Character.isISOControl(c) && c!='\n' && c!='\t')) { throw AssignmentFailure.invalid(); }
        return value.strip();
    }
    public static long revision(Long value) {
        if(value==null || value<0) { throw AssignmentFailure.invalid(); }
        return value;
    }
    public static void bounds(int page,int size) { if(page<0 || page>10000 || size<1 || size>100) { throw AssignmentFailure.invalid(); } }
}
