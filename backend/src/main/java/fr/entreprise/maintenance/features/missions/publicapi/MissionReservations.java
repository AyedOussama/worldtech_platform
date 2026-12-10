package fr.entreprise.maintenance.features.missions.publicapi;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import fr.entreprise.maintenance.features.identity.publicapi.IdentitySession;

/**
 * Capacité dédiée du lot 08 : verrouiller une mission et faire évoluer son état de réservation.
 * Les montants restent les révisions append-only du module missions ; aucun accès SQL intermodule.
 * Ordre de verrouillage imposé aux appelants : mission d'abord, puis leurs propres lignes.
 */
public interface MissionReservations {
    enum Stage { DRAFT, PUBLISHED, AWAITING_CONFIRMATION, PLANNED, EXPIRED }
    record Reservable(UUID missionId, UUID accountId, UUID siteId, Stage stage, long financialRevision, long version,
            Instant windowStart, Instant windowEnd) { }
    /** Conditions publiées d'une révision : HT, EUR, forfaits. {@code expenses} null signifie non renseigné. */
    record Terms(long revision, BigDecimal remuneration, BigDecimal expenses) { }
    /** Projection publique : jamais d'adresse, de contact, de compte, de ticket ni de motif interne. */
    record PublicMission(UUID missionId, String title, String publicSummary, List<String> skills, Instant windowStart, Instant windowEnd,
            BigDecimal publicLatitude, BigDecimal publicLongitude, String publicLabel, Stage stage, Terms currentTerms) { }

    Reservable lock(UUID missionId);
    Reservable lockForAdministrator(IdentitySession actor, UUID accountId, UUID siteId, UUID missionId);
    Reservable readForAdministrator(IdentitySession actor, UUID accountId, UUID siteId, UUID missionId);
    Terms currentTerms(Reservable mission);
    /** PUBLISHED → AWAITING_CONFIRMATION. */
    Reservable reserve(Reservable current, Instant now);
    /** AWAITING_CONFIRMATION → PLANNED. */
    Reservable confirm(Reservable current, Instant now);
    /** AWAITING_CONFIRMATION ou PLANNED → PUBLISHED si la fenêtre n'a pas commencé, sinon EXPIRED. */
    Reservable reopen(Reservable current, UUID actor, Instant now);
    Map<UUID, PublicMission> publicMissions(List<UUID> missionIds);
    /** Vue ADMIN transverse (file des candidatures) : rattachement compte/site pour ouvrir la mission ; ni montant ni adresse. */
    record AdminMission(UUID missionId, UUID accountId, UUID siteId, String title, String publicLabel, Stage stage,
            Instant windowStart, Instant windowEnd, long financialRevision) { }
    /** Lecture sans verrou ; l'appelant a déjà vérifié le rôle ADMIN (MFA récente). */
    Map<UUID, AdminMission> adminMissions(List<UUID> missionIds);
}
