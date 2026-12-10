# Lot 08 — candidatures, réservation et affectation unique

09/12/2026. **Backend implémenté et vérifié localement** ([preuves et limites](preuves/lot-08-verifications.md)). Interfaces livrées et vérifiées localement le même jour : backoffice FE08 (`worldtech-front`) et application mobile technicien (`worldtech-mobile`, voir son README). Aucune approbation de production.

## Décisions confirmées par le responsable (09/12/2026)

- **Candidature simple.** Un TECHNICIAN actif peut candidater à une mission `PUBLISHED` dont la fenêtre n'a pas commencé. Il n'y a ni contrôle de compétences ni contrôle de distance : la découverte reste indicative. Il y a une candidature logique par couple mission/technicien. Le technicien la retire librement tant qu'elle n'est pas sélectionnée, et peut la soumettre de nouveau après un retrait ou une non-sélection.
- **Le technicien voit les conditions qu'il accepte.** Toute candidature porte la révision financière vue par le technicien. Si cette révision n'est plus la révision courante, la candidature est refusée (409 `ASSIGNMENT_TERMS_CHANGED`).
- **Sélection ADMIN = réservation.** La mission passe à `AWAITING_CONFIRMATION` et sort de la découverte. Le délai de confirmation est de 24 h par défaut, réglable de 1 à 72 h, et il est toujours borné au début de la fenêtre d'intervention.
- **Révisions pendant la réservation.** L'ADMIN peut encore réviser les conditions d'une mission réservée. Le technicien doit alors confirmer la révision courante, sinon il reçoit un 409. Après confirmation, aucune révision n'est possible : l'avenant est reporté à un lot ultérieur.
- **Confirmation.** La mission passe à `PLANNED` et les conditions acceptées sont copiées dans l'affectation (révision, rémunération, frais, EUR, HT). Les autres candidatures soumises deviennent `NOT_SELECTED`.
- **Refus, expiration ou libération.** La mission revient automatiquement à `PUBLISHED` si sa fenêtre n'a pas commencé, sinon elle passe à `EXPIRED`. Les autres candidatures restent valables.
- **Libération ADMIN.** Après confirmation, seul l'ADMIN peut libérer l'affectation, avec un motif obligatoire (2 000 caractères, sans caractère de contrôle).

## États

| Objet | États | Transitions |
|---|---|---|
| Mission | `DRAFT`, `PUBLISHED`, `AWAITING_CONFIRMATION`, `PLANNED`, `EXPIRED` | publication (lot 07) ; sélection → `AWAITING_CONFIRMATION` ; confirmation → `PLANNED` ; refus/expiration/libération → `PUBLISHED` ou `EXPIRED` |
| Candidature | `SUBMITTED`, `WITHDRAWN`, `SELECTED`, `NOT_SELECTED` | retrait seulement depuis `SUBMITTED` ; nouvelle soumission depuis `WITHDRAWN`/`NOT_SELECTED` |
| Affectation | `RESERVED`, `CONFIRMED`, `DECLINED`, `EXPIRED`, `RELEASED` | confirmation ou refus par le technicien, expiration par le job, libération ADMIN depuis `RESERVED`/`CONFIRMED` |

Une réservation dont l'échéance est atteinte ne se confirme plus (409 `ASSIGNMENT_EXPIRED`), même si le job ne l'a pas encore traitée. Le job (`app.assignments.expiry-enabled`, toutes les 60 s, 50 réservations par passage) la clôt et rouvre la mission. Il est désactivé dans le profil de test, qui l'appelle explicitement.

## Architecture

Le nouveau module `assignments` possède les candidatures, leur historique et les affectations. Il ne lit ni n'écrit aucune table d'un autre module. Il passe par des ports publics :

- `missions.publicapi.MissionReservations` : verrouillage de la mission, autorisation ADMIN du site via `AssetAccess`, conditions courantes, changements d'état versionnés avec audit, événements et passage en `EXPIRED`. Il impose une transaction `MANDATORY`.
- `identity.publicapi.TechnicianEligibility` : compte ACTIVE, email vérifié, rôle TECHNICIAN seul. Le compte est verrouillé `FOR SHARE` le temps de la sélection.
- `technicians.publicapi.TechnicianDirectory` : prénom, nom, ville de base et compétences déclarées du candidat, pour l'ADMIN. Ni email ni téléphone.

**Ordre de verrous unique.** La mission est toujours verrouillée avant la candidature ou l'affectation. La concurrence est donc sérialisée par la mission, et l'index unique partiel garantit au plus une affectation `RESERVED`/`CONFIRMED` par mission, même en cas de bogue applicatif.

**Idempotence.** Chaque commande exige un `Idempotency-Key`, autorisée et verrouillée avant le rejeu. Les commandes ADMIN exigent en plus `If-Match` sur la version de mission (412 si la version est périmée) ; la réponse renvoie le nouvel `ETag` de la mission.

## Contrat HTTP

[OpenAPI 0.11.0](../openapi/maintenance-api.json) : **136 chemins, 113 schémas**, lots antérieurs compris (0.10.0 au 09/12/2026, file transverse ajoutée le 10/12/2026).

### Administration (WEB, ADMIN, MFA récente)

Préfixe : `/api/web/v1/admin/client-accounts/{accountId}/sites/{siteId}/missions/{missionId}`.

| Commande | Comportement |
|---|---|
| GET `/applications` | Page des candidatures (filtre `state`), avec le candidat (prénom, nom, ville, compétences déclarées) |
| POST `/applications/{applicationId}/select` | If-Match + Idempotency-Key ; corps `{confirmationHours?}` (1–72, défaut 24) ; crée la réservation |
| GET `/assignments` | Historique des affectations, conditions acceptées et motif de libération |
| POST `/assignments/{assignmentId}/release` | If-Match + Idempotency-Key ; `{reason}` obligatoire |

File transverse du tableau de bord : GET `/api/web/v1/admin/mission-applications/pending?size=` (1–100, défaut 20). Elle renvoie les candidatures `SUBMITTED`, les plus récentes d'abord, limitées aux missions encore attribuables (`PUBLISHED`, fenêtre non commencée). Chaque élément porte le candidat (sans email ni téléphone) et la mission (compte, site, titre, libellé public, fenêtre, révision). `total` compte les candidatures retenues parmi les 500 plus récentes ; `truncated` signale que ce plafond de lecture est atteint. Réponse `no-store`.

### Technicien (MOBILE, TECHNICIAN actif)

Préfixe : `/api/mobile/v1/technician`.

| Commande | Comportement |
|---|---|
| POST `/missions/{missionId}/applications` | `{financialRevision}` vue ; candidature ou nouvelle soumission |
| POST `/missions/{missionId}/applications/withdraw` | Retrait avant sélection |
| GET `/applications` | Ses candidatures et la mission publique associée |
| GET `/assignments` | Ses affectations ; conditions courantes jointes tant que l'affectation est `RESERVED` |
| POST `/assignments/{assignmentId}/confirm` | `{financialRevision}` courante obligatoire |
| POST `/assignments/{assignmentId}/decline` | Refus d'une réservation |

Erreurs : 400 entrée invalide ; 404 mission non visible, ou candidature ou affectation d'un autre technicien (aucune distinction) ; 409 état, conditions changées, réservation échue ou technicien non éligible ; 412 version de mission périmée. Les corps mobiles sont limités à 4 Kio.

## Migration, événements et privilèges

- **V21** (additive) :
  - élargit `mission.state` à `varchar(24)` et étend les contraintes d'état de mission ;
  - crée `mission_application`, `mission_application_history` (append-only) et `mission_assignment` (instantané des conditions acceptées, motif de libération) ;
  - ajoute l'index unique partiel `mission_assignment_one_active_idx` et l'index des échéances ;
  - ajoute les FK composites vers mission et révisions financières.
- **V22** (additive) : index partiel `mission_application_submitted_idx (created_at DESC, application_id) WHERE state='SUBMITTED'` pour la file transverse.
- **Runtime** : `SELECT` et `INSERT` sur les trois tables. `UPDATE` limité aux colonnes d'état, de décision, d'instantané et de version. Aucun `DELETE` et aucun DDL.
- **Outbox** : `APPLICATION_SUBMITTED`, `APPLICATION_WITHDRAWN`, `ASSIGNMENT_RESERVED`/`CONFIRMED`/`DECLINED`/`EXPIRED`/`RELEASED` et `MISSION_EXPIRED`. Ce sont des métadonnées seulement ; aucun email ni notification n'est envoyé dans ce lot.
- **Audit** : `MISSION_APPLICATION_CHANGED` et `MISSION_ASSIGNMENT_CHANGED`, dans la même transaction.
- **Découverte (lot 07)** : elle exclut désormais les missions dont la fenêtre a commencé.

## Limites et suite

- **Pas de notification au technicien** : il ne reçoit rien lors de la sélection, de l'approche de l'échéance ou de la libération.
- **Pas d'avenant** après confirmation, pas de candidature conditionnée aux compétences ou à la distance, pas de réaffectation automatique au candidat suivant.
- **Interfaces** : backoffice FE08 (liste des candidatures, sélection, libération) et mobile (candidature, retrait, confirmation sur la révision courante, refus) livrés localement. Les types générés du frontend doivent être régénérés depuis l'OpenAPI et non édités à la main.
- **Ce que la recette ne prouve pas** : la charge cible, plusieurs instances du job d'expiration (la sérialisation par la mission rend leur concurrence sûre, mais ce cas n'a pas été mesuré), une revue humaine indépendante ou un déploiement.

Suite possible : **09 — documents**.
