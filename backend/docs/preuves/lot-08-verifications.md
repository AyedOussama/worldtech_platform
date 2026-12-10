# Preuves et limites — lot 08 (backend)

09/12/2026. Recette locale sous Windows, JDK **25**, Maven Wrapper hors ligne, PostgreSQL **18.6**/PostGIS réel via Testcontainers. Aucune CI distante, aucun déploiement, aucune approbation de production.

## Commandes exécutées

```bash
export JAVA_HOME=".../jdk25/jdk-25.0.5.1+2"
./mvnw -o verify -Dit.test=AssignmentsIT,MissionsIT
./mvnw -o verify
```

Résultat final de `verify` :

```text
Tests run: 176, Failures: 0, Errors: 0, Skipped: 0   (Surefire)
Tests run: 175, Failures: 0, Errors: 0, Skipped: 0   (Failsafe)
BUILD SUCCESS
```

Soit **351 tests Java**, zéro échec, erreur ou test ignoré. Flyway : `Successfully applied 21 migrations to schema "app", now at version v21` puis `Successfully validated 21 migrations`.

## Couverture réellement exercée

### Tests unitaires et de contrat

- **`AssignmentDomainTest` (16 tests)** :
  - délai de confirmation (24 h par défaut, refus hors 1–72 h, y compris aux bornes entières) ;
  - échéance bornée au début de la fenêtre, refus si la fenêtre a commencé ;
  - motif de libération (vide, 2 001 caractères, NUL, séquence d'échappement) ;
  - révision et pagination ;
  - échéance d'une réservation (l'instant exact est échu) et affectation confirmée jamais échue ;
  - nouvelle soumission d'une candidature, données incomplètes, `toString` expurgé.
- **`IdentityContractTest`** : OpenAPI 0.10.0 identique aux routes livrées des deux nouveaux contrôleurs (135 chemins, 110 schémas).
- **ArchUnit** (`ArchitectureRulesTest`, `ProductionArchitectureTest`) : `assignments` n'utilise que des `publicapi`, le domaine reste sans Spring, JDBC ni Jakarta, et aucun cycle n'existe entre modules.

### `AssignmentsIT` (9 tests, HTTP réel + PostgreSQL)

1. **Parcours nominal** :
   - candidature idempotente et doublon refusé (409) ;
   - liste ADMIN sans email ni téléphone ;
   - sélection avec If-Match/ETag : mission `AWAITING_CONFIRMATION`, retirée de la découverte, nouvelle candidature refusée ;
   - affectation d'un autre technicien → 404 ;
   - confirmation : conditions figées, mission `PLANNED`, autres candidatures `NOT_SELECTED`, révision refusée après confirmation.
2. **Révision pendant la réservation** : la confirmation avec l'ancienne révision donne 409 `ASSIGNMENT_TERMS_CHANGED` ; avec la révision courante, elle réussit.
3. **Expiration avant le début de la fenêtre** : confirmation tardive → 409 `ASSIGNMENT_EXPIRED`, le job expire une fois de manière idempotente, la mission revient à `PUBLISHED`, l'autre candidat est sélectionnable et l'échéance de 24 h est bornée au début de la fenêtre.
4. **Expiration après le début de la fenêtre** : la mission passe à `EXPIRED`, avec l'événement `MISSION_EXPIRED`.
5. **Refus, retrait, nouvelle soumission et libération** : refus et libération ADMIN motivée (motif vide → 400) rouvrent la mission ; l'historique et le motif sont lisibles.
6. **Deux sélections concurrentes** (même version de mission) : une seule réservation (200), l'autre reçoit 412.
7. **Confirmation concurrente avec le job d'expiration** : un seul résultat ; une affectation confirmée n'expire jamais.
8. **Mauvais acteurs, états et canaux, sans effet de bord** :
   - ADMIN sans MFA et CLIENT → 403 ;
   - délai 0 ou 73 h → 400 ;
   - version périmée → 412 ; candidature inconnue → 404 ;
   - technicien suspendu → 409 `TECHNICIAN_NOT_ELIGIBLE` ; brouillon ou mission inconnue → 404 ;
   - corps incomplet → 400 ; sans jeton → 401 ; technicien en attente d'admission → 403 ;
   - après ces refus : mission toujours `PUBLISHED`, aucune affectation créée.
9. **Garanties en base** :
   - l'index unique partiel refuse une deuxième affectation active insérée directement en SQL ;
   - le rôle runtime `maint_app` reçoit 42501 pour un `DELETE` sur les trois tables et pour un `UPDATE` de `technician_user_id` ou `expires_at`.

### Non-régression

- **`MissionsIT` (10 tests)** : compatible avec les nouveaux états et le filtre de découverte « fenêtre non commencée ».
- **Tests de migration** : compteurs relevés de un pour V21 (21 migrations ; 10 comptes/parc, 14 admission, 8 contrats/tickets, 5 missions).

## Anomalies trouvées et corrigées pendant la recette

- `mission.state varchar(16)` ne pouvait pas contenir `AWAITING_CONFIRMATION` : V21 élargit la colonne à `varchar(24)`. V21 n'avait été appliquée à aucune base persistante.
- Les listes ADMIN des candidatures et des affectations étaient en `readOnly`, alors que l'autorisation de site verrouille le compte : elles passent en transaction ordinaire, comme les listes de missions.
- Robustesse des tests : base partagée entre tests (réservations résiduelles neutralisées avant chaque test), horloge figée (ordre déterministe) et arrondi microseconde de PostgreSQL (tolérance de 1 ms).

## Environnement Docker local

Conteneur backend reconstruit le 09/12/2026 : Flyway affiche `Migrating schema "app" to version "21 - mission applications and assignments"` puis `Successfully applied 1 migration ... now at version v21`. L'application démarre, et `GET /api/mobile/v1/technician/applications` sans jeton répond 401. Aucun parcours métier n'a été rejoué sur cette base.

## Non vérifié

- **Interfaces** : ni le frontend Angular (FE08) ni l'application Flutter ne consomment encore ces routes.
- **Hors recette** : la charge cible, plusieurs instances du job d'expiration, les notifications (aucune n'est envoyée), une revue de sécurité humaine indépendante et un déploiement.
