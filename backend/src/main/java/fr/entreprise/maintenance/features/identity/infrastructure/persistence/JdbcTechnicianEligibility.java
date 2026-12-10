package fr.entreprise.maintenance.features.identity.infrastructure.persistence;

import java.util.UUID;
import fr.entreprise.maintenance.features.identity.publicapi.TechnicianEligibility;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

@Repository
@Transactional(propagation=Propagation.MANDATORY)
public class JdbcTechnicianEligibility implements TechnicianEligibility {
    private final JdbcTemplate jdbc;
    public JdbcTechnicianEligibility(JdbcTemplate jdbc) { this.jdbc=jdbc; }
    @Override public boolean eligible(UUID user) {
        // FOR SHARE : une suspension concurrente attend la fin de la sélection, ou la sélection voit la suspension.
        return !jdbc.query("SELECT 1 FROM app.app_user u JOIN app.local_credential c USING(user_id) WHERE u.user_id=? "
                        +"AND u.status='ACTIVE' AND c.email_verified_at IS NOT NULL "
                        +"AND EXISTS(SELECT 1 FROM app.user_role r WHERE r.user_id=u.user_id AND r.role='TECHNICIAN') "
                        +"AND NOT EXISTS(SELECT 1 FROM app.user_role r WHERE r.user_id=u.user_id AND r.role<>'TECHNICIAN') FOR SHARE OF u",
                (row,index)->1,user).isEmpty();
    }
}
