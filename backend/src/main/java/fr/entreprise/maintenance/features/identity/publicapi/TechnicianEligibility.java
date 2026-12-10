package fr.entreprise.maintenance.features.identity.publicapi;

import java.util.UUID;

/** Recontrôle serveur d'un technicien désigné par un ADMIN : compte ACTIVE, email vérifié, seul rôle TECHNICIAN. */
public interface TechnicianEligibility {
    /** Verrouille la ligne utilisateur en partage pour la durée de la transaction appelante, puis répond. */
    boolean eligible(UUID userId);
}
