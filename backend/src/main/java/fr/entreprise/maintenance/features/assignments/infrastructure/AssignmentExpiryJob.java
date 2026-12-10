package fr.entreprise.maintenance.features.assignments.infrastructure;

import fr.entreprise.maintenance.features.assignments.application.AssignmentExpiry;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/** Lots bornés ; chaque réservation expire dans sa propre transaction, avec le même ordre de verrous que la confirmation. */
@Component
@ConditionalOnProperty(name="app.assignments.expiry-enabled",havingValue="true")
public class AssignmentExpiryJob {
    private static final Logger LOG=LoggerFactory.getLogger(AssignmentExpiryJob.class);
    private final AssignmentExpiry expiry;
    public AssignmentExpiryJob(AssignmentExpiry expiry) { this.expiry=expiry; }
    @Scheduled(fixedDelayString="${app.assignments.expiry-millis:60000}",initialDelayString="${app.assignments.expiry-millis:60000}")
    public void run() {
        int expired=expiry.expireDue();
        if(expired>0) { LOG.info("Reservations expired: {}",expired); }
    }
}
