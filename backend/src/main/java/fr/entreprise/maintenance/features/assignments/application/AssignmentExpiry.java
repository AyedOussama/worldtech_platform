package fr.entreprise.maintenance.features.assignments.application;

import java.time.Clock;
import fr.entreprise.maintenance.features.assignments.domain.AssignmentStore;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/** Sélectionne un lot de réservations échues puis expire chacune dans une transaction courte et indépendante. */
@Component
public class AssignmentExpiry {
    static final int BATCH=50;
    private static final Logger LOG=LoggerFactory.getLogger(AssignmentExpiry.class);
    private final AssignmentStore store;
    private final AssignmentService service;
    private final TransactionTemplate transactions;
    private final Clock clock;
    public AssignmentExpiry(AssignmentStore store,AssignmentService service,PlatformTransactionManager manager,Clock clock) {
        this.store=store; this.service=service; this.transactions=new TransactionTemplate(manager); this.clock=clock;
    }
    public int expireDue() {
        var due=transactions.execute(status->store.due(clock.instant(),BATCH));
        int expired=0;
        for(var item:due==null?java.util.List.<AssignmentStore.Due>of():due) {
            try {
                if(service.expire(item.missionId(),item.assignmentId())) { expired++; }
            } catch (RuntimeException failure) {
                // Commande concurrente ou refus métier : la réservation sera réexaminée au prochain passage.
                LOG.warn("Reservation expiry skipped: {}",failure.getClass().getSimpleName());
            }
        }
        return expired;
    }
}
