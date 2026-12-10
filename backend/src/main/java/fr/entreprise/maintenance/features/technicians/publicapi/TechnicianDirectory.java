package fr.entreprise.maintenance.features.technicians.publicapi;

import java.util.List;
import java.util.Map;
import java.util.UUID;

/** Fiche minimale d'un candidat pour l'ADMIN : ni téléphone, ni email, ni CV, ni historique d'admission. */
public interface TechnicianDirectory {
    record Candidate(UUID userId, String firstName, String lastName, String baseCity, List<String> declaredSkills) { }
    Map<UUID, Candidate> candidates(List<UUID> userIds);
}
