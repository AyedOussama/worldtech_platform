# Note de passation — Projet WorldTech

_Portail client, backoffice administrateur et application mobile technicien_

Version 1.0 • 8 décembre 2026 • Document de reprise destiné au prochain agent

---

## 0. Objet et mode d'emploi de ce document

Ce fichier complète le `Cahier_des_charges_maintenance_informatique_v0_3.md`. Le cahier décrit **le besoin produit**. Cette note décrit **ce qui existe réellement dans le dépôt**, **ce qui a été fait pendant les sessions de développement**, **l'état exact des environnements et des données**, puis **tout ce qui reste à faire**, avec les dépendances et les pièges connus.

À lire dans cet ordre pour reprendre le projet :

1. Ce document, en entier.
2. `worldtech_platform/Cahier_des_charges_maintenance_informatique_v0_3.md` (le besoin).
3. `worldtech_platform/backend/AGENTS.md`, `worldtech_platform/backend/README-dev.md`, `worldtech_platform/backend/docs/plan-lots.md`.
4. `worldtech_platform/worldtech-front/AGENTS.md`, `worldtech_platform/worldtech-front/SUIVI_DES_LOTS.md`, `worldtech_platform/worldtech-front/README.md`.
5. `worldtech_platform/worldtech-mobile/README.md` et le code `worldtech-mobile/lib/`.

> **Avertissement important sur la documentation existante.** Le `SUIVI_DES_LOTS.md` du frontend s'arrête officiellement à FE03, mais le code réel va plus loin : le backoffice admin (missions, techniciens, clients) est déjà implémenté. À l'inverse, certains README sont en retard sur les ports et la version OpenAPI réels. **Le code et les bases de données priment sur ces documents.** Les écarts connus sont listés au §14.

---

## 1. Résumé exécutif

WorldTech est un outil de maintenance informatique avec trois rôles :

- **ADMIN** : backoffice web Angular. Invite et valide les clients, valide les techniciens, gère comptes/sites/parc, contrats, tickets, missions et, à terme, affectations et rapports.
- **CLIENT** : portail web Angular responsive. Déclare et suit les incidents de ses sites, consulte ses rapports. **Le portail client est encore un stub** (une seule page d'entrée).
- **TECHNICIAN** : application mobile Flutter. Découvre les missions publiées autour de lui, gère son dossier de candidature, et à terme candidate, réalise et documente ses interventions.

Trois sous-projets cohabitent dans `worldtech_platform/` :

| Sous-projet | Technologie | État général |
|---|---|---|
| `backend/` | Java 25, Spring Boot 4.1.2, PostgreSQL/PostGIS, Flyway | Lots **00 à 07** livrés et vérifiés localement. Lots **08 à 14** à faire. |
| `worldtech-front/app/` | Angular 22.2.5, Material/CDK 22.2.6, Node 26 | FE00–FE03 + Login V1 + backoffice admin réel (missions, techniciens, clients). Portail client non commencé. |
| `worldtech-mobile/` | Flutter/Dart, `material_ui`, HTTP, stockage sécurisé | Authentification, onboarding technicien, profil + CV, découverte de missions. Pas encore de candidature, détail mission, intervention, rapport ni hors-ligne. |

Le dépôt est un vrai dépôt Git (voir §2). **Des modifications ne sont pas encore commitées** (voir §2 et §6).

Le dernier parcours fonctionnel de bout en bout possible aujourd'hui s'arrête à :

> connexion mobile technicien actif → découverte des missions publiées non expirées → consultation de la liste → ouverture du profil/dossier.

Le parcours cible complet (client → ticket → mission → candidature → affectation → intervention → rapport → attestation → clôture) **n'est pas encore réalisable** : les lots backend 08 à 10 et les écrans correspondants manquent.

---

## 2. Dépôt, branches et état Git

| Élément | Valeur constatée le 8 décembre 2026 |
|---|---|
| Racine du dépôt | `C:\Users\MSI\Documents\WorldTech\worldtech_platform` |
| Branche courante | `dev` |
| Remote `origin` | `https://github.com/AyedOussama/worldtech_platform.git` |
| Dernier commit | `da9c8713ca43378758736a14ad18d4daa94d4965` — 2026-12-04 15:13:46 +0100 — « backend et frontend » |
| Branche `main` | `609c133` — « first commit » |
| État du worktree | **Modifications non commitées** |

Modifications non commitées au moment de la rédaction :

```text
modified:   worldtech-front/app/src/app/features/admin/missions/admin-missions-page.html
modified:   worldtech-front/app/src/app/features/admin/missions/admin-missions-page.ts
untracked:  worldtech-front/app/src/app/features/admin/missions/mission-status.ts
untracked:  worldtech-front/app/src/app/features/admin/missions/mission-status.spec.ts
modified:   backend/src/main/resources/application-dev.yaml
modified:   backend/src/main/java/fr/entreprise/maintenance/bootstrap/security/IdentityWebSecurityConfiguration.java
modified:   backend/src/test/java/fr/entreprise/maintenance/bootstrap/security/IdentityCookiePolicyTest.java
modified:   backend/AUTHENTIFICATION.md
modified:   backend/README-dev.md
untracked:  NOTE_DE_PASSATION_WORLDTECH.md
```

Les quatre premiers fichiers correspondent au correctif « missions expirées » décrit au §6. Les trois fichiers backend de code/configuration et les deux documents backend correspondent au correctif de session du backoffice décrit au §6.7. Cette note de passation est elle-même un nouveau fichier non suivi. **Tout est fonctionnel, testé et buildé, mais pas commité.** Le prochain agent doit relire puis commiter s'il conserve ces changements. Ne pas faire de `git reset` destructif, ne pas pousser sans instruction.

Le fichier `worldtech_platform/Cahier_des_charges_maintenance_informatique_v0_3.md` est suivi par Git et ne fait pas partie des modifications en cours.

---

## 3. Environnements locaux réellement observés

### 3.1 Services en cours d'exécution

| Service | Adresse réelle observée | État |
|---|---|---|
| Backend Spring Boot | `http://127.0.0.1:18080` | `GET /health` → `200 {"status":"UP"}` |
| Frontend Angular (dev) | `http://localhost:4200` | Serveur de développement actif |
| PostgreSQL/PostGIS maintenance | conteneur `maintenance-dev-db-1`, publié sur `127.0.0.1:5433` | `healthy` |
| Mailpit maintenance | conteneur `maintenance-dev-mailpit-1`, SMTP `127.0.0.1:1125`, UI `127.0.0.1:8125` | `healthy` |

**Attention aux conflits de ports.** D'autres projets tournent sur la machine et occupent les ports « classiques » :

- `taxikiwi-postgres-1` occupe `5432` ;
- `taxikiwi-adminer-1` occupe `8080` ;
- `taxikiwi-mailpit-1` occupe `1025` et `8025`.

C'est pour cela que WorldTech a été lancé sur **18080** (backend) et **5433** (DB), avec Mailpit sur **1125/8125**. Le proxy Angular réel (`worldtech-front/app/proxy.conf.json`) pointe bien vers `http://127.0.0.1:18080`. Le mobile, lui, pointe par défaut vers `http://127.0.0.1:18080` (et `http://10.0.2.2:18080` sur émulateur Android).

**Session du backoffice en développement.** Depuis le correctif du §6.7, le profil `dev` utilise une inactivité de **8 h** (`spring.session.timeout`, surchargeable par `MAINT_WEB_SESSION_TIMEOUT`) et un cookie `MAINT_DEV_SESSION` persistant **8 h**. La limite absolue reste **8 h** (`app.identity.web-absolute` dans `application.yaml`). Le profil `prod` conserve la politique confirmée : **30 min d'inactivité / 8 h absolues** et cookie de session non persistant.

> Les README du backend et du frontend mentionnent encore `8080`/`5432` et une version OpenAPI 0.7.0. Ce sont des informations **périmées** pour l'instance actuelle. Se fier aux valeurs ci-dessus et au fichier `proxy.conf.json`.

### 3.2 Base de données

- Conteneur : `maintenance-dev-db-1`.
- Accès : `docker exec maintenance-dev-db-1 psql -U postgres -d maintenance`.
- Base : `maintenance`, schéma applicatif `app`.
- Fuseau : **UTC** (`now()` observé à `2026-12-08 10:01:25+00`).
- 51 tables applicatives présentes.
- Migrations Flyway appliquées jusqu'à **V20**.

Extrait des tables : `app_user`, `local_credential`, `user_role`, `mfa_credential`, `auth_session`, `spring_session`, `mobile_access_token`, `mobile_refresh_token`, `client_invitation`, `client_onboarding`, `technician_onboarding`, `technician_cv_document`, `client_account`, `client_member`, `site`, `site_access_grant`, `site_access_policy`, `equipment`, `asset_change`, `maintenance_contract`, `contract_revision`, `contract_sla_rule`, `ticket`, `ticket_change`, `ticket_internal_note`, `ticket_public_message`, `client_financial_proposal`, `mission`, `mission_skill`, `mission_financial_revision`, `command_receipt`, `business_event_outbox`, `mail_outbox`, `audit_event`, `flyway_schema_history`.

---

## 4. Ce qui est fait — Backend Spring Boot

### 4.1 Lots livrés

| Lot | Contenu livré | Preuves / état |
|---|---|---|
| **00 — Cadrage** | Inspection, 3 ADR, versions/sources, carte des modules, matrice de droits, ASVS, modèle de preuves. | Documenté. |
| **01 — Socle** | Projet Maven unique, wrapper officiel, JDK 25, Boot 4.1.2, refus HTTP par défaut, `/health`, erreurs `application/problem+json`, ArchUnit, CI initiale. | Vérifié localement (Surefire + Failsafe). |
| **02 — Infrastructure** | Secrets privés avec ACL, lock d'images, Docker Compose, PostgreSQL/PostGIS, 3 rôles SQL (`postgres`, `maint_migrator`, `maint_app`), Flyway append-only, image non-root. | Vérifié localement. |
| **03 — Identité** | Identité locale UUID, Argon2id, session web Spring Session JDBC + CSRF, jetons mobiles opaques (access/refresh, rotation, révocation de famille), MFA ADMIN TOTP + recovery codes, réauthentification récente, vérification email/reset, outbox mail chiffrée, Google OAuth optionnel **désactivé**. | Vérifié localement. Google réel non validé. |
| **04 — Onboarding** | Invitation client (lien à usage unique, expiration configurable, renvoi), dossiers client et technicien (brouillon, soumission idempotente, complément, refus, approbation), approbation technicien avec **CV PDF téléversé** (multipart, 5 Mo max, signature `%PDF-`, SHA-256, stockage PostgreSQL `bytea`, téléchargement ADMIN privé). | Vérifié localement. **Antivirus non livré** (lot 09). |
| **05 — Comptes / sites / parc** | Comptes BUSINESS/INDIVIDUAL depuis dossiers approuvés, membres CLIENT, sites, équipements, habilitations explicites par liste ou ALL, lecture CLIENT scoping SQL, écriture ADMIN seule, archivage/historiques append-only, ETag/If-Match. | Vérifié localement, 243 tests Java + 6 Python à l'époque. |
| **06 — Contrats / tickets** | Contrats par révisions immuables, couverture explicite sites/équipements, calendriers 24/7 ou plages + exceptions, règles SLA sans défaut implicite, tickets par site autorisé, propositions financières CLIENT facultatives HT/EUR, qualification/traitement/résolution ADMIN, confirmation CLIENT, notes internes séparées, outbox/audit atomiques. | Vérifié localement, 293 tests Java + 6 Python à l'époque. |
| **07 — Missions / géographie** | Mission ADMIN par site autorisé, ticket/révision contractuelle facultatifs mais cohérents, publication avec première révision financière, révisions suivantes append-only avec motif, compétences, fenêtre UTC, point public approximatif séparé du point privé, index GiST. Découverte mobile TECHNICIAN actif vérifié, rayon 10–200 km, compétences, fenêtre, curseur keyset, projection publique sans adresse/contact. | Vérifié localement, 320–325 tests Java selon les comptes rendus. |

### 4.2 Contrat HTTP actuel (résumé)

| Domaine | Routes principales |
|---|---|
| Santé | `GET /health` |
| Auth web | `GET /api/web/v1/auth/csrf`, `POST /auth/login`, `POST /auth/logout`, `GET /api/web/v1/me`, vérification/reset/MFA |
| Auth mobile | `POST /api/mobile/v1/auth/login`, `/auth/refresh`, `/auth/logout`, `GET /api/mobile/v1/me`, `/auth/logout-all` |
| Onboarding | `POST /api/web/v1/admin/client-invitations`, `/onboarding/client/*`, `/onboarding/technician/*` (web et mobile), CV PDF multipart |
| Décisions admin | `/api/web/v1/admin/onboardings/{clients,technicians}/*` (review, request-information, reject, approve) |
| Comptes/parc | `/api/web/v1/admin/client-accounts/*`, `GET /api/web/v1/client/accounts/*` |
| Contrats | `/api/web/v1/admin/client-accounts/{accountId}/contracts/*`, lecture CLIENT par site |
| Tickets | `/api/web/v1/{client/accounts,admin/client-accounts}/{accountId}/sites/{siteId}/tickets/*` |
| Missions admin | `/api/web/v1/admin/client-accounts/{accountId}/sites/{siteId}/missions/*` (`POST` création, `GET` liste/détail, `POST .../publish`, `POST .../financial-revisions`, `GET .../financial-revisions`) |
| Découverte mobile | `GET /api/mobile/v1/technician/missions/nearby?latitude=&longitude=&radiusKm=&skills=&from=&to=&cursor=&size=` |

Règles transverses déjà appliquées : `If-Match: "<version>"` sur les modifications, clé d'idempotence sur les commandes, versions optimistes, erreurs expurgées avec `traceId`, `no-store`, aucun SQL/secret dans les réponses, `BigDecimal`/`numeric` pour l'argent, UTC, horloge injectée, un seul rôle métier par utilisateur, autorisations rejouées avant idempotence.

### 4.3 OpenAPI

- Fichier : `backend/openapi/maintenance-api.json`.
- Version réelle constatée : **OpenAPI 3.1.0, `info.version = 0.9.0`**.
- **125 chemins, 95 schémas** (les README annoncent encore 122/94 ou 0.7.0 : information périmée).

### 4.4 Tests et vérifications backend

Dernière recette complète documentée : **325 tests Java (159 Surefire + 166 Failsafe)**, zéro échec/erreur/skip au 3 décembre 2026. Python : `python -B -m unittest discover -s scripts/tests -v`. Validation statique : `python -B scripts/validate-pack.py`.

Le backend a été modifié uniquement pour le correctif de session du backoffice (§6.7), puis reconstruit et redémarré. Il tourne sur le port 18080 avec la base locale ; `GET /health` répond `{"status":"UP"}`.

**Limites backend connues :**

- Google OAuth **désactivé** ; aucun parcours fournisseur réel validé.
- Antivirus/quarantaine absents ; le CV PDF est relu manuellement.
- Aucun envoi email réel (Mailpit local seulement).
- TLS de production, restauration, pentest et déploiement non exécutés.
- Les lots 08 à 14 sont absents (voir §9).

---

## 5. Ce qui est fait — Frontend Angular

### 5.1 Socle et identité (FE00–FE03 + Login V1)

- Application **standalone**, CSR/zoneless, Angular **22.2.5**, Angular Material/CDK **22.2.6** (MIT), TypeScript **6.0.3**, Lucide **1.71.0**.
- Node **26.13.0** / npm **11.20.0** ; le projet refuse une version incompatible (`engine-strict`).
- **Outils gratuits uniquement** : pas de PrimeNG/PrimeUIX/PrimeIcons ni template payant. Décision `docs/adr/ADR005_OUTILS_LIBRES.md`.
- Thèmes clair/sombre/système, accessibilité clavier, polices IBM Plex auto-hébergées, icônes Lucide.
- `/connexion` : identité locale Spring, cookie HttpOnly, CSRF JSON gardé en mémoire, confirmation `/me` avant accès privé. La page Login V1 utilise les actifs fournis.
- Routes publiques : `/connexion`, `/auth/mot-de-passe-oublie`, `/auth/password-reset`, `/auth/email-verification`, `/auth/mfa`, `/auth/securite`, `/compte/acces`, `/acces-refuse`, `/session-indisponible`, 404.
- Routes privées protégées par `requireSession` : `/client` et `/admin`, lazy-loaded.
- MFA ADMIN : enrôlement, récupération, réauthentification, renouvellement/remplacement, codes de récupération.
- Gestion CSRF, expiration, invalidation inter-onglets, requêtes privées tardives.
- `/compte/acces` distingue attente, suspension, refus et parcours technicien Flutter.
- **Google reste désactivé** (`googleLoginEnabled: false`) : le callback web actuel n'est pas un parcours Angular validé.
- Configuration runtime publique : `app/public/runtime-config.json` (`apiBaseUrl: "/api/web/v1"`, `googleLoginEnabled: false`, `telemetryEnabled: false`). Jamais de secrets dans ce fichier.
- Types TypeScript générés depuis l'OpenAPI réel dans `app/src/app/api/generated/` ; ne pas modifier à la main.

### 5.2 Backoffice admin réellement implémenté

Le shell privé admin expose : **Mon accès**, **Missions**, **Techniciens**, **Clients**, **Sécurité**.

#### Page d'entrée `/admin`
Tableau de bord avec raccourcis vers missions, techniciens, clients, sécurité.

#### `/admin/missions` — le plus complet
- Sélection **compte client** puis **site** (chargement en cascade).
- File de missions avec filtres **Toutes / À publier / Publiées / Expirées** et compteurs.
- Création d'un brouillon : titre, résumé public, compétences, fenêtre début/fin, latitude/longitude publiques, libellé public.
- Publication avec conditions financières : rémunération HT/EUR obligatoire, frais HT/EUR facultatifs, motif facultatif.
- Révisions financières immuables et historique.
- Détail mission : fenêtre, localisation publique, compétences, résumé, conditions courantes, prochaine action.
- Gestion d'idempotence et de version (`If-Match`) côté client ; rechargement de la mission.
- **Correctif récent « missions expirées »** : voir §6.

#### `/admin/techniciens`
- Filtres **En attente / Validés**.
- Liste des dossiers d'admission et détail (identité, ville de base, rayon, compétences, état, historique).
- Téléchargement du **CV PDF** via la session ADMIN (blob `application/pdf`, nom/taille/date/SHA affichés).
- Décisions : **valider**, **demander un complément**, **refuser**, avec motif et contrôle de version.
- Rappel explicite : relire le CV avant validation.

#### `/admin/clients`
- Filtres **Validés / En attente**.
- Comptes clients validés et dossiers d'admission en attente.
- Détail compte, résumé du parc (`/summary`), détail admission, historique.

#### Limites du backoffice
- **Pas de page** contrats, tickets, équipements, affectations, rapports, indicateurs, notifications.
- Les comptes/sites/équipements ne sont pas éditables dans l'UI (l'API le permet pour ADMIN).
- Pas d'écran de sélection des candidatures (lot 08 absent).
- Pas d'écran d'invitation client depuis l'UI (l'API existe).

### 5.3 Portail client

`/client` affiche uniquement un en-tête et le texte :

> « Les sites et incidents seront disponibles après leur intégration. Aucune donnée fictive n'est affichée dans cet espace. »

**Aucune fonctionnalité client réelle** (tickets, sites, parc, contrats, rapports) n'est branchée.

### 5.4 Catalogue de développement

Routes `/dev`, `/dev/admin/tickets`, `/dev/client/incidents` : maquettes FE02 avec fixtures, explicitement marquées « données fictives, aucun envoi au serveur ». Ces routes et imports sont exclus du build de production par remplacement de configuration de développement.

### 5.5 Composants partagés

`shared/ui/` : `access-denied`, `confirm-dialog`, `empty-state`, `error-summary`, `money-display`, `not-found`, `page-header`, `status-label`, `status-page`, `theme-picker`, `timeline`.

### 5.6 Tests et commandes frontend

- 12 fichiers `.spec.ts` (unitaires Vitest via le builder Angular).
- Tests Playwright : `test:e2e` (dev 4310), `test:e2e:production` (4173), `test:e2e:login` (4320), `test:e2e:integration` (Spring réel isolé 18083 + front 4311 + base éphémère).
- `npm run check` enchaîne licences, `api:verify`, lint, typecheck, tests, build production, vérification d'absence de fixtures.
- Dernières vérifications du correctif expirées : voir §6.4.

---

## 6. Travail réalisé dans la dernière session

### 6.1 Demande initiale

L'utilisateur a signalé : « les missions ne s'affichent pas au technicien dans l'application mobile ».

Puis : « je veux que les missions expirées ne s'affichent pas avec les missions en attente ou les missions finies ».

Après analyse, l'utilisateur a confirmé que le correctif devait s'appliquer **uniquement au backoffice admin `/admin/missions`**. Il avait aussi choisi précédemment « diagnostic seulement » pour les données.

### 6.2 Diagnostic du problème mobile

Le code mobile et le backend n'étaient **pas** en cause :

1. La découverte mobile appelle `GET /api/mobile/v1/technician/missions/nearby`.
2. Le SQL de `JdbcMissionDiscovery` filtre `state='PUBLISHED' AND m.window_end > ?` avec l'heure courante.
3. En base, les **5 missions** existantes avaient toutes une `window_end` en **novembre 2026**, donc **antérieure au 8 décembre 2026** : le backend retournait légitimement une liste vide.
4. Côté compte, l'app exige `AccountView.isActiveTechnician` (utilisateur `ACTIVE`, email vérifié, rôle `TECHNICIAN`). Les comptes `PENDING` affichent l'écran de statut, pas la liste.
5. Constat à l'époque : `jassem@gmail.com` était ACTIVE ; `yanis@gmail.com` et `ousseme@gmail.com` étaient PENDING. (Depuis, `yanis@gmail.com` a été approuvé — voir §7.)
6. Un test de reproduction avec une mission PUBLISHED future pour `jassem@gmail.com` a renvoyé `200` avec la mission, puis la mission/session/jeton temporaires ont été supprimés.

**Conclusion : aucune modification mobile ou backend n'était nécessaire.** Le problème venait des données expirées et du statut des comptes.

### 6.3 Correctif implémenté dans le backoffice admin

Le backend renvoie toujours toutes les missions (contrat API inchangé). Le tri est fait **côté Angular**, dans `/admin/missions`.

Règle retenue :

> Une mission est **expirée** dès que sa `windowEnd <= now`, **quel que soit son état** (`DRAFT` ou `PUBLISHED`). Un brouillon dont la fenêtre est passée ne peut de toute façon plus être publié : le serveur exige une fin future (`requirePublishable`).

Conséquences dans l'UI :

- **« Toutes »** n'affiche que les missions non expirées (brouillons + publiées actives).
- **« À publier »** n'affiche que les brouillons non expirés.
- **« Publiées »** n'affiche que les missions publiées non expirées.
- **« Expirées »** (nouveau filtre) affiche toutes les missions dont la fenêtre est terminée.
- Libellé d'état : `Brouillon`, `Publiée` ou **`Expirée`** (ton neutre).
- Prochaine action : `À publier`, `Révision possible` ou **`Mission terminée`**.
- En-tête : `X missions · Y à publier · Z publiées · N expirées`.
- La sélection par défaut se fait parmi les missions visibles du filtre courant ; si aucune, la sélection est vidée.
- Le compteur du rail affiche `filtrées sur (all + expired)`.

### 6.4 Fichiers créés / modifiés

| Fichier | Nature |
|---|---|
| `worldtech-front/app/src/app/features/admin/missions/mission-status.ts` | **Créé**. Helpers `isMissionExpired`, `missionDisplayState`, `matchesMissionFilter`, types `MissionQueueFilter` / `MissionDisplayState`. |
| `worldtech-front/app/src/app/features/admin/missions/mission-status.spec.ts` | **Créé**. 4 tests unitaires (brouillon futur, mission expirée publiée, brouillon périmé, limite exacte). |
| `worldtech-front/app/src/app/features/admin/missions/admin-missions-page.ts` | **Modifié**. Compteurs, filtrage, labels, état d'affichage, sélection par défaut. |
| `worldtech-front/app/src/app/features/admin/missions/admin-missions-page.html` | **Modifié**. Bouton « Expirées », compteur, bindings `displayState`. |

### 6.5 Vérifications réellement exécutées

| Commande | Résultat |
|---|---|
| `npm run typecheck` | OK |
| `npx ng test --watch=false --include app/features/admin/missions/mission-status.spec.ts` | **4/4 tests passés** |
| `npx eslint <fichiers modifiés>` | OK |
| `npm run build` | OK |

Seul avertissement : budget SCSS préexistant de `login-page.scss` (4,25 ko pour un budget de 4 ko), sans rapport avec le correctif.

**Non exécuté :** parcours E2E connecté au backoffice réel (mots de passe des comptes de démo non connus), tests mobile, tests backend.

### 6.6 Limites du correctif

- Le backend n'exclut pas les expirées de l'API : c'est un choix de présentation frontend. Si l'on veut un filtre serveur, c'est un changement de contrat séparé.
- Les 2 brouillons de novembre sont classés « Expirées » car ils ne sont plus publiables. Si le produit préfère les garder dans « À publier », il faut modifier `isMissionExpired` pour ne cibler que les `PUBLISHED`.
- Aucun test E2E ni capture d'écran de cette page n'a été produit.
- **Les modifications ne sont pas commitées.**

### 6.7 Correctif « déconnexion automatique » du backoffice

**Symptôme signalé.** Le backoffice se déconnecte tout seul et l'administrateur doit se reconnecter puis ressaisir son code TOTP à 6 chiffres.

**Cause réelle.** Deux expirations indépendantes ne avaient pas la même durée :

| Mécanisme | Durée constatée | Effet |
|---|---|---|
| `spring.session.timeout` (Spring Session JDBC) | **30 min d'inactivité** | Le cookie pointe vers une session supprimée ; `/me` renvoie `401` et Angular redirige vers `/connexion`. |
| `app.identity.web-absolute` (`auth_session.expires_at`) | **8 h absolues** | La session d'identité serveur restait valide, mais elle n'était plus joignable après l'expiration Spring. |
| Cookie `MAINT_DEV_SESSION` | **cookie de session** (aucun `Max-Age`) | Fermer/réouvrir le navigateur perdait aussi la session. |
| MFA ADMIN | obligatoire à chaque nouvelle connexion | D'où la ressaisie des 6 chiffres après chaque expiration. |

Preuves observées avant correctif : `app.spring_session.max_inactive_interval = 1800` pour les sessions web, `auth_session.expires_at` à +8 h, `Set-Cookie: MAINT_DEV_SESSION=...; Path=/; HttpOnly; SameSite=Lax` sans `Max-Age`, et plusieurs `LOGIN_SUCCEEDED` / `MFA_PROVED` dans `audit_event` à intervalles rapprochés.

**Correctif appliqué (développement uniquement).**

- `application-dev.yaml` : `spring.session.timeout: ${MAINT_WEB_SESSION_TIMEOUT:8h}`. La limite absolue de 8 h reste appliquée par `auth_session` ; on aligne l'inactivité sur cette limite.
- `application-dev.yaml` : `app.identity.cookie-max-age-seconds: 28800` pour que le cookie survive à la fermeture du navigateur pendant la journée de travail.
- `IdentityWebSecurityConfiguration.identityCookieSerializer(...)` : nouvelle propriété `app.identity.cookie-max-age-seconds` (défaut `-1`, donc cookie de session) passée à `DefaultCookieSerializer.setCookieMaxAge(...)`.
- `IdentityCookiePolicyTest` : signature mise à jour + test du cookie persistant de développement.
- **Le profil `prod` n'est pas modifié** : `application.yaml` garde `spring.session.timeout: 30m`, `web-absolute: 8h`, et le cookie reste un cookie de session (la propriété par défaut vaut `-1`).

**Fichiers modifiés.**

| Fichier | Nature |
|---|---|
| `backend/src/main/resources/application-dev.yaml` | Timeout de session dev 8 h + cookie persistant 8 h. |
| `backend/src/main/java/fr/entreprise/maintenance/bootstrap/security/IdentityWebSecurityConfiguration.java` | Lecture de `app.identity.cookie-max-age-seconds` et application au cookie. |
| `backend/src/test/java/fr/entreprise/maintenance/bootstrap/security/IdentityCookiePolicyTest.java` | Tests cookie de session prod / cookie persistant dev. |

**Vérifications réellement exécutées.**

| Commande / contrôle | Résultat |
|---|---|
| `.\mvnw.cmd -q -Dtest=IdentityCookiePolicyTest test` (JDK 25) | OK, 2 tests passés. |
| `.\mvnw.cmd -DskipTests package` (JDK 25) | `BUILD SUCCESS`, JAR reconstruit. |
| Redémarrage du JAR sur `127.0.0.1:18080` | `GET /health` → `200 {"status":"UP"}`. |
| `curl -D - /api/web/v1/auth/csrf` | `Set-Cookie: MAINT_DEV_SESSION=...; Max-Age=28800; Expires=...; Path=/; HttpOnly; SameSite=Lax`. |
| Requête SQL sur la nouvelle session | `app.spring_session.max_inactive_interval = 28800` (8 h). |

**Non exécuté / limites.**

- Pas de parcours navigateur connecté complet : les mots de passe des comptes de démo ne sont pas connus.
- Pas de `.\mvnw.cmd verify` complet (Docker + Failsafe) pour ce changement de configuration ; seul le test ciblé et le packaging ont été lancés.
- `python -B scripts/validate-pack.py` n'a pas pu être exécuté : aucun interpréteur Python fonctionnel n'est disponible dans le shell courant (le stub Microsoft Store ne compte pas). Le fichier `application.yaml` de base n'a pas été modifié, donc l'assertion `spring.session.timeout == 30m` reste valable.
- L'administrateur doit **se reconnecter une dernière fois** après le redémarrage pour obtenir une nouvelle session et le nouveau cookie. Ensuite, il reste connecté jusqu'à 8 h, y compris après fermeture/réouverture du navigateur.
- Après 8 h absolues, une reconnexion et un nouveau code TOTP restent nécessaires. Aucun mécanisme « appareil de confiance » ne contourne le MFA : ce serait une décision de sécurité distincte.
- Le profil `prod` conserve 30 min d'inactivité. Pour l'allonger en production, définir `SPRING_SESSION_TIMEOUT` (ou `MAINT_WEB_SESSION_TIMEOUT` si le profil le prévoit) et, si souhaité, `app.identity.cookie-max-age-seconds`, après validation de la politique de sécurité.

---

## 7. État exact des données de démonstration

Base `maintenance` au 8 décembre 2026.

### 7.1 Comptes utilisateurs

| Email | Rôle | Statut | Email vérifié | Remarque |
|---|---|---|---|---|
| `admin.demo@worldtech.local` | ADMIN | ACTIVE | oui | MFA TOTP activé |
| `client.demo@worldtech.local` | CLIENT | ACTIVE | oui | membre du compte WorldTech Demo |
| `jassem@gmail.com` | TECHNICIAN | ACTIVE | oui | dossier technicien APPROVED |
| `yanis@gmail.com` | TECHNICIAN | ACTIVE | oui | dossier APPROVED, CV PDF présent (approuvé le 8 décembre) |
| `ousseme@gmail.com` | TECHNICIAN | PENDING | oui | dossier DRAFT |
| `tech.demo@worldtech.local` | TECHNICIAN | PENDING | oui | dossier DRAFT |
| `mobile.test.1795508513@worldtech.local` | TECHNICIAN | ACTIVE | oui | dossier DRAFT |

### 7.2 Compte client, site, membre

| Élément | Valeur |
|---|---|
| Compte | `WorldTech Demo`, type `BUSINESS`, id `8bbb9301-a0b6-4b99-b0fd-7eb5804fa4c3` |
| Membre CLIENT | `client.demo@worldtech.local` |
| Site | `Site démo BE07`, id `d421d526-4e9c-47d1-9048-aca8777882f0` |

### 7.3 Missions existantes (toutes sur le site de démo)

| Titre | État | Début (UTC) | Fin (UTC) | Affichage admin |
|---|---|---|---|---|
| Maintenance réseau démo BE07 | PUBLISHED | 2026-11-18 10:27 | 2026-11-18 11:27 | Expirée |
| Test UI BE07.1 1795077635014 | PUBLISHED | 2026-11-19 09:40 | 2026-11-19 13:40 | Expirée |
| Maintenance réseau | DRAFT | 2026-11-19 10:24 | 2026-11-19 14:24 | Expirée |
| Test UI BE07.1 1795082404858 | DRAFT | 2026-11-19 11:00 | 2026-11-19 15:00 | Expirée |
| Test UI BE07.1 1795082498728 | PUBLISHED | 2026-11-25 08:00 | 2026-11-25 12:00 | Expirée |

**Conséquences à retenir :**

- Depuis le correctif, **les 5 missions apparaissent uniquement sous « Expirées »**. « Toutes », « À publier » et « Publiées » sont à 0.
- Pour tester la découverte mobile, il faut **créer une mission PUBLISHED avec `window_end` dans le futur** (par l'UI admin ou par une commande SQL explicitement autorisée). Sans cela, la liste mobile sera vide, même pour un technicien actif : c'est le comportement correct, pas un bug.
- Les missions sont toutes rattachées au seul site `Site démo BE07`.

### 7.4 Mots de passe et secrets

- Les mots de passe des comptes de démo **ne sont pas dans le dépôt**.
- Le secret TOTP de l'ADMIN est chiffré dans `app.mfa_credential` ; sa valeur en clair n'est pas disponible.
- Aucun compte ADMIN par défaut ni secret n'est livré. Le bootstrap ADMIN se fait hors HTTP via `AdministratorBootstrapService` (voir `backend/docs/lot-03-identite.md` et `AUTHENTIFICATION.md`).
- Ne pas inventer de mot de passe, ne pas afficher de secret dans un document ou une capture.

---

## 8. Règles métier et invariants à ne pas casser

Ces règles sont déjà appliquées par le backend et doivent guider la suite.

### 8.1 Rôles et identité

- Exactement trois rôles : **ADMIN**, **CLIENT**, **TECHNICIAN**. Pas de rôle organisateur séparé.
- Web : session serveur Spring Security + cookie HttpOnly + CSRF. Pas de JWT web.
- Mobile : jetons opaques aléatoires, empreintes en base, expiration/révocation, rotation atomique du refresh, détection de réutilisation, révocation de famille.
- MFA ADMIN obligatoire avant toute fonction privilégiée, y compris après Google.
- Google optionnel, désactivé. Jamais de fusion automatique par email.
- Aucun formulaire ne choisit un rôle, une approbation, un propriétaire ou un prix publié.

### 8.2 Isolation et autorisations

- Un client ne voit jamais les tickets, documents, coordonnées, équipements ou sites d'un autre client.
- Les requêtes sont **scopées en SQL avant pagination, compteurs et exports**.
- Les gardes de route Angular ne remplacent jamais l'autorisation serveur.
- Les comptes PENDING/SUSPENDED n'ont pas les opérations métier réservées aux ACTIVE.

### 8.3 Objets métier

- **Ticket** : besoin du client. Peut exister sans mission, peut être résolu à distance.
- **Mission** : créneau publié et conditions financières. Un ticket peut avoir plusieurs missions.
- **Candidature** : un technicien postule. **Ce n'est pas une affectation.**
- **Affectation** : sélection ADMIN + confirmation TECHNICIAN, une seule active par mission.
- **Intervention** : exécution terrain.
- **Rapport** : compte rendu versionné ; un rapport attesté est immuable, correction = nouvelle version.
- **Attestation client** : état distinct du résultat technique.
- Proposition financière CLIENT, montants publiés ADMIN et conditions acceptées TECHNICIAN restent **distincts et versionnés**.
- Aucun paiement, facture, marge automatique, GPS continu ou application mobile client dans le périmètre.

### 8.4 Données et concurrence

- `BigDecimal`/`numeric` pour l'argent, devise et base explicites. Jamais `double`/`float`.
- `null ≠ zéro` pour les frais/montants facultatifs.
- Horloge injectée, UTC, fuseau du site explicite.
- Expiration vérifiée au moment de la commande, pas seulement par un job.
- Versions optimistes, `If-Match`, conflits `409`/`412` explicites, idempotence liée acteur/opération/clé/empreinte.
- Migrations Flyway **append-only** ; ne jamais réécrire une migration appliquée.
- Pas de `ddl-auto=update/create` en production.
- Aucun mail/HTTP/PDF pendant un verrou SQL ; outbox pour les effets externes.

### 8.5 Règle d'expiration des missions (nouvelle, frontend admin)

- `isMissionExpired(mission, now)` : `new Date(windowEnd) <= now`.
- `missionDisplayState` : `EXPIRED` si expirée, sinon `DRAFT` ou `PUBLISHED`.
- `matchesMissionFilter` : `ALL` exclut les expirées ; chaque autre filtre compare l'état d'affichage.
- La limite exacte (`windowEnd == now`) est expirée.
- Découverte mobile : `state='PUBLISHED' AND window_end > now` (backend, déjà en place).

---

## 9. Reste à faire — Backend (lots 08 à 14)

### 9.1 Lot 08 — Candidatures et affectations

**Objectif :** rendre une mission réservable, avec sélection et confirmation atomiques.

À livrer :

- Module `applications` (candidatures + affectations).
- Un TECHNICIAN actif vérifié peut candidater à une mission publiée, dans sa fenêtre et son rayon, avec ses compétences.
- Une seule candidature par technicien et mission ; une seule affectation active par mission (index unique partiel en base).
- ADMIN examine les candidatures, sélectionne un technicien ; le technicien confirme ou refuse dans un délai configurable ; expiration et nouvelle sélection possibles.
- Snapshot des conditions financières/contractuelles acceptées.
- Verrouillage de la mission et ordre de verrouillage cohérent ; opérations concurrentes testées.
- Endpoints ADMIN de liste/sélection et endpoints mobiles de candidature/confirmation.
- Événements outbox + audit.
- Tests négatifs : double candidature, double sélection, confirmation après expiration, version périmée, accès d'un technicien non éligible.

**Dépendance :** lot 07 (fait). **Bloque :** lot 10.

### 9.2 Lot 09 — Documents privés

**Objectif :** chaîne documentaire complète avec stockage privé et scan.

À livrer :

- Stockage objet privé (Garage optionnel déjà prévu dans Compose, non démarré) ou solution équivalente.
- Upload, quotas, types autorisés, autorisation par parent métier, liens temporaires.
- Quarantaine puis scan antivirus ; comportement explicite si le scan est indisponible.
- Remplacement du contournement actuel du CV (stockage `bytea` + revue humaine) par la chaîne complète.
- Tests : accès inter-comptes refusé, URL directe refusée, indisponibilité du scan, pièce non scannée non téléchargeable.
- Ce lot est **requis avant de présenter l'approbation technicien comme complète**.

**Dépendances :** lots 04 et 05. **Parallélisable** avec 06–08. **Bloque :** lot 10.

### 9.3 Lot 10 — Interventions, rapports et attestation

**Objectif :** exécution terrain et preuve.

À livrer :

- Module `interventions`.
- Préparation, démarrage, temps passés, actions, tests, difficultés, éléments restants.
- Photos et pièces privées (via lot 09).
- Rapport versionné (brouillon, soumis, validé, correction demandée) ; aucune perte des versions antérieures.
- Attestation client : recueillie, refusée, signataire absent, rattachée à une version précise ; nom/qualité/date.
- PDF généré côté serveur après synchronisation, avec historique.
- Rejeu hors ligne idempotent, conflits de réaffectation/version périmée explicites, sans écrasement silencieux.
- Revue ADMIN, demande de correction, validation.
- La fin d'une intervention ne ferme pas automatiquement le ticket.

**Dépendances :** lots 08 + 09. **Bloque :** FE10 et le parcours complet.

### 9.4 Lot 11 — Notifications complètes

**Objectif :** compléter l'outbox minimale existante.

À livrer :

- Workers de livraison, reprises, déduplication, suivi des échecs.
- Canaux email/push, liens vers les ressources, revalidation du statut courant à l'ouverture.
- Traitement multi-instance.
- Ne pas envoyer de secret/lien brut dans les logs ou notifications non autorisées.

**Dépendance :** événements des lots précédents. L'outbox minimale existe dès 03/04.

### 9.5 Lot 12 — SLA et statistiques

**Objectif :** indicateurs contractuels bornés.

À livrer :

- Calcul des échéances selon contrat, calendrier, priorités, pauses autorisées ; pas de suspension universelle implicite.
- Respect des engagements, tickets réouverts, passages multiples, interventions non réalisées.
- Agrégats bornés, isolation des données par client/site.
- Tableaux de bord ADMIN et, si prévu, CLIENT.

**Dépendances :** lots 06 à 11 selon l'indicateur. **Bloque :** FE12.

### 9.6 Lot 13 — Performance et observabilité

**Objectif :** mesurer et sécuriser l'exploitation.

À livrer :

- Tests de charge réalistes, analyse SQL/index, seuils mesurés.
- Métriques, logs corrélés, alertes, absence de secrets.
- Instrumentation minimale déjà présente à conserver.

**Dépendance :** parcours métier concernés.

### 9.7 Lot 14 — Production et recette

**Objectif :** rendre le pilote déployable.

À livrer :

- CI complète, scans, SBOM, staging effectif.
- TLS vérifié, gestion des secrets, proxy, CSP.
- Restauration mesurée, sauvegarde.
- Revue humaine sécurité, pentest indépendant, correction et retest des constats critiques/élevés.
- Recette des parcours complets et validation produit.
- Aucun déploiement public n'est autorisé par le seul lot 00.

**Dépendance :** tous les lots nécessaires au pilote.

### 9.8 Réserves backend transverses

- Google OAuth réel non validé ; garder `googleLoginEnabled=false`.
- Antivirus absent jusqu'au lot 09.
- SMTP réel/HTTPS de production non exécutés.
- Migrations non appliquées à une base de production.
- Version `int64` des versions exposée en `number` côté TypeScript : conserver les ETag opaques, ne pas parser en entier pour de longues versions.
- Documentation README partiellement périmée (ports, version OpenAPI, nombre de chemins).

---

## 10. Reste à faire — Frontend Angular (FE04 à FE14)

Rappel : le code réel contient déjà une partie de FE04/FE05/FE07 côté admin. Le tableau ci-dessous décrit **ce qui manque**.

| Lot | Attendu | État / reste à faire |
|---|---|---|
| **FE04 — Onboarding** | Invitation client, acceptation, dossier, soumission, suivi des états ; décisions admin. | Côté admin : décisions techniciens/clients déjà présentes. **Manque** : parcours client d'acceptation d'invitation et de complétion de dossier ; création d'invitation depuis l'UI admin. |
| **FE05 — Comptes/sites/équipements** | Périmètres compte/site, parc, habilitations. | Admin : liste/détail comptes + résumé parc. **Manque** : édition comptes/membres/droits, sites, équipements, habilitations ; portail client complet. |
| **FE06 — Tickets/contrats** | Déclaration, suivi, qualification, contrats/calendriers. | **Tout le parcours client et admin tickets/contrats reste à faire.** Les écrans `/dev` sont des maquettes fictives. |
| **FE07 — Missions** | Publication et révisions. | **Largement fait côté admin** (création brouillon, publication, révisions, historique, filtres dont expirées). **Manque** : édition des champs publics d'un brouillon (l'API actuelle n'expose que création/publication/révision), éventuelles vues globales. |
| **FE08 — Affectations** | Candidatures, sélection, suivi de confirmation. | **À faire**, dépend du backend lot 08. |
| **FE09 — Documents** | Uploads privés, état de scan. | **À faire**, sauf le téléchargement CV admin déjà livré. Dépend du backend lot 09. |
| **FE10 — Rapports** | Revue des versions, PDF, attestation. | **À faire**, dépend des lots 08–10. |
| **FE11 — Notifications** | Liens, lecture, rafraîchissement. | **À faire**, dépend du backend lot 11. |
| **FE12 — Indicateurs** | Agrégats SLA/statistiques. | **À faire**, dépend du backend lot 12. |
| **FE13 — Performance/accessibilité** | Profilage, corrections, audits. | **À faire** après les parcours. |
| **FE14 — Livraison** | CI, déploiement, recette. | **À faire**. |

### 10.1 Décisions encore ouvertes (docs/ARBITRAGES.md)

- **A03** : actifs de marque et police officiels (le logo actuel est repris du frontend, mais la charte complète n'est pas validée).
- **A05** : champs et pièces exacts du dossier technicien.
- **A08** : contrats/calendriers au-delà du contrat courant.
- **A09** : délais et expiration de confirmation d'affectation.
- **A10** : modification après accord et réaffectation.
- **A11** : attestation web éventuelle et délégation.
- **A12** : agenda avancé / carte web (licence à évaluer).
- **A13** : définition des indicateurs et périodes.
- **A14** : domaines, environnement, CSP.
- **A15** : politique Git/CI distante.
- **A16** : génération API / `operationId` manquants.
- **A17** : colonnes/recherche tickets absentes de l'API.
- **A18** : avis npm dans l'outillage.

### 10.2 Écarts de documentation frontend

- `SUIVI_DES_LOTS.md` s'arrête à FE03 et ne mentionne pas le backoffice admin réel.
- `README.md` et `app/README.md` annoncent OpenAPI 0.6.0 et des ports différents.
- Le compteur de tests et les captures FE03 restent des preuves historiques, pas une validation du backoffice admin ajouté ensuite.

---

## 11. Reste à faire — Mobile Flutter

### 11.1 Déjà implémenté

- **Splash** et **onboarding** (3 pages de présentation).
- **Inscription technicien** (`POST /api/mobile/v1/onboarding/technician/register`).
- **Connexion** email/mot de passe, jetons opaques, stockage sécurisé (`flutter_secure_storage`), refresh, déconnexion.
- **Bootstrap de session** et `/me`.
- **Dossier technicien** : démarrage/chargement, édition (nom, prénom, téléphone, ville de base, rayon 10–200 km, compétences), upload CV PDF (5 Mo max), soumission idempotente et versionnée.
- **Découverte de missions** :
  - latitude/longitude saisies, villes rapides Paris/Lyon/Marseille/Bordeaux ;
  - rayon 10 à 200 km ;
  - pagination par curseur ;
  - liste avec titre, fenêtre, compétences, distance, conditions financières ;
  - états chargement/erreur/vide ;
  - carte de statut si compte non actif ;
  - rafraîchissement et déconnexion.
- **Profil** accessible depuis l'espace missions.

### 11.2 Non implémenté (fonctionnalités « bientôt disponible » ou absentes)

- Détail complet d'une mission (le bouton mène à un message « bientôt disponible »).
- Candidature à une mission, suivi des candidatures.
- Confirmation/refus d'une affectation.
- Préparation d'intervention, navigation, carte.
- Exécution : actions, tests, temps, difficultés, éléments restants.
- Photos et pièces privées.
- Rapport, attestation client, clôture de visite.
- Hors-ligne : base locale, synchronisation, conflits, purge, indicateur de synchronisation.
- Notifications push et liens profonds.
- Rémunération (menu « bientôt disponible »).
- Paramètres (menu « bientôt disponible »).
- Support WorldTech (menu « bientôt disponible »).
- Écrans de suivi de dossier plus riches (l'écran profil couvre l'essentiel).
- Builds signés Android/iOS et publication store.

### 11.3 Configuration mobile

- API par défaut : `http://127.0.0.1:18080` ; émulateur Android : `http://10.0.2.2:18080`.
- Surcharge : `flutter run --dart-define=API_BASE_URL=http://192.168.1.20:18080`.
- Dépendances : `material_ui ^1.11.0`, `file_selector ^1.1.0`, `http ^1.6.0`, `http_parser ^4.1.2`, `flutter_secure_storage ^11.2.0`.
- 7 fichiers de tests dans `test/` ; non relancés dans la dernière session.
- Copie éventuelle : `C:\Users\MSI\Documents\WorldTech\worldtech` (à vérifier avant modification ; ne pas éditer deux copies en divergent).

### 11.4 Ordre recommandé pour le mobile

1. Candidature + « mes candidatures » (dès BE08).
2. Confirmation d'affectation.
3. Détail mission et préparation.
4. Exécution + photos + rapport + attestation (BE10).
5. Hors-ligne et synchronisation (BE10).
6. Notifications (BE11).
7. Rémunération/paramètres/support.

---

## 12. Parcours cible de bout en bout et état actuel

Parcours de première livraison (issu du cahier) :

> Inviter et valider un client → déclarer un ticket → qualifier et publier une mission → recevoir les candidatures → sélectionner et confirmer un technicien → réaliser et attester la visite → soumettre le rapport → traiter la résolution du ticket.

| Étape | Backend | Frontend | Mobile | État |
|---|---|---|---|---|
| Inviter/valider un client | Fait (lot 04) | Décision admin partielle ; parcours client absent | — | **Partiel** |
| Déclarer un ticket | Fait (lot 06) | **Absent** | — | **Bloqué frontend** |
| Qualifier/publier une mission | Fait (lot 07) | **Fait** (admin) | — | **Fait** |
| Découvrir les missions | Fait (lot 07) | — | **Fait** | **Fait** (si missions futures) |
| Candidater | **Absent (lot 08)** | — | **Absent** | **À faire** |
| Sélectionner/confirmer | **Absent (lot 08)** | **Absent** | **Absent** | **À faire** |
| Réaliser/attester | **Absent (lot 10)** | **Absent** | **Absent** | **À faire** |
| Rapport/revue | **Absent (lot 10)** | **Absent** | **Absent** | **À faire** |
| Résolution ticket | Partiel (lot 06) | **Absent** | — | **Partiel** |

---

## 13. Commandes utiles pour reprendre

### 13.1 Backend

Depuis `worldtech_platform/backend` (PowerShell) :

```powershell
.\mvnw.cmd -version
python -B scripts/init-dev.py
$env:MAINT_LOCAL_DIR = python -B scripts/init-dev.py --print-local-dir
$env:MAINT_SECRETS_DIR = "$env:MAINT_LOCAL_DIR/secrets"
python -B scripts/lock-images.py
docker compose --env-file infra/images.lock.env -f infra/compose.dev.yaml up -d --wait db mailpit
.\mvnw.cmd verify
.\mvnw.cmd spring-boot:run
```

Notes :

- JDK **25**, Docker, Python 3.11+.
- `verify` exige Docker et exécute les tests SQL réels ; ne pas le remplacer par `mvnw test`.
- L'instance locale actuelle écoute **18080** ; vérifier la commande de lancement utilisée (profil/port) avant de conclure à un écart.
- Base actuelle : conteneur `maintenance-dev-db-1`, port publié **5433**.

### 13.2 Frontend

Depuis `worldtech_platform/worldtech-front/app` :

```powershell
npm ci
npm start          # http://localhost:4200, proxy /api -> 127.0.0.1:18080
npm run typecheck
npm run lint
npm test
npm run build
npm run check
npm run api:verify
npm run test:e2e
npm run test:e2e:integration
```

- Node **26.13.0** / npm **11.20.0**.
- Le proxy lit `proxy.conf.json` (cible 18080).
- Ne pas arrêter le serveur personnel sur 4200 pour les tests Playwright (ports dédiés).

### 13.3 Mobile

Depuis `worldtech_platform/worldtech-mobile` :

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
flutter build apk --release --split-per-abi
```

Surcharge d'API :

```powershell
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:18080
```

### 13.4 Base de données

```powershell
docker exec maintenance-dev-db-1 psql -U postgres -d maintenance -c "select now();"
docker exec maintenance-dev-db-1 psql -U postgres -d maintenance -c "select title,state,window_start,window_end from app.mission order by window_start;"
docker exec maintenance-dev-db-1 psql -U postgres -d maintenance -c "select c.email_display,u.status,string_agg(r.role,',') roles from app.app_user u left join app.local_credential c on c.user_id=u.user_id left join app.user_role r on r.user_id=u.user_id group by c.email_display,u.status order by c.email_display;"
```

Pour tester la découverte mobile, créer ou mettre à jour une mission avec `window_end` future **et** `state='PUBLISHED'`. Le plus propre est de le faire via l'UI admin `/admin/missions`. Toute modification directe en SQL doit être explicitement demandée et tracée.

---

## 14. Risques, pièges et points d'attention

1. **Missions toutes expirées.** C'est la première cause d'une liste mobile vide. Vérifier `window_end > now()` avant de suspecter le code.
2. **Statut du compte technicien.** `canDiscover` exige ACTIVE + email vérifié + rôle TECHNICIAN. Un compte PENDING voit l'écran de statut, pas les missions. `ousseme` et `tech.demo` sont encore PENDING.
3. **Modifications non commitées.** Les correctifs « missions expirées » (frontend) et « session backoffice » (backend) sont dans le worktree. Ne pas les perdre par un reset ; les relire et les committer.
4. **Ports partagés avec TaxiKiwi.** 5432/8080/1025/8025 sont occupés par un autre projet. WorldTech utilise 18080/5433/1125/8125.
5. **Documentation partiellement périmée.** README ports et version OpenAPI ; `SUIVI_DES_LOTS` incomplet. Le code réel et la base priment.
6. **Google désactivé.** Ne pas activer `googleLoginEnabled` sans callback Angular validé et recette fournisseur.
7. **Antivirus absent.** Le CV PDF est accepté après revue humaine. Ne pas présenter la chaîne documentaire comme complète.
8. **Aucun mot de passe de démo connu.** Ne pas inventer de credentials ; utiliser le bootstrap ADMIN hors HTTP ou demander à l'utilisateur.
9. **Deux copies mobiles possibles.** `worldtech_platform\worldtech-mobile` et `C:\Users\MSI\Documents\WorldTech\worldtech`. Vérifier laquelle est utilisée avant d'éditer.
10. **Avertissement build SCSS.** `login-page.scss` dépasse le budget (4,25 ko / 4 ko). Préexistant, non bloquant, sans rapport avec les missions.
11. **Versions `int64` en `number`.** Les types générés ne qualifient pas les très longues versions ; conserver les ETag opaques.
12. **Ne pas modifier les fichiers générés** `api/generated/*` à la main ; régénérer depuis OpenAPI.
13. **Pas de `git init`/push/reset destructif** sans instruction.
14. **Le backend ne filtre pas les expirées pour l'admin.** Le tri est frontend ; ne pas supposer que l'API exclut ces missions.
15. **Les tests Playwright ne prouvent pas Spring Security.** Distinguer les preuves simulées des preuves réelles.
16. **Session backoffice :** en dev, 8 h d'inactivité et cookie persistant 8 h ; en prod, 30 min/8 h et cookie de session. Ne pas confondre `spring.session.timeout` (inactivité Spring) et `app.identity.web-absolute` (limite absolue `auth_session`). Un changement de l'un sans l'autre recrée le symptôme de déconnexion.

---

## 15. Prochaines étapes recommandées

### Immédiat (avant tout nouveau développement)

1. Relire le diff des 4 fichiers du correctif expirées et des 3 fichiers du correctif session.
2. Se reconnecter une fois au backoffice (le backend a été redémarré) et vérifier que la session survit au-delà de 30 min d'inactivité et à la fermeture/réouverture du navigateur.
3. Recharger `/admin/missions` avec un rafraîchissement forcé et confirmer que les 5 missions n'apparaissent que sous **Expirées**.
4. Commiter les correctifs sur `dev` avec des messages explicites (si l'utilisateur le demande).
5. Créer une mission **PUBLISHED future** pour permettre un test mobile réel avec `jassem@gmail.com` ou `yanis@gmail.com`.

### Tranche suivante cohérente

6. **Backend lot 08** : candidatures et affectations.
7. **Frontend FE08** : liste des candidatures et sélection admin.
8. **Mobile** : candidater, voir ses candidatures, confirmer/refuser une affectation.
9. Mettre à jour les preuves et les comptes rendus.

### Ensuite

10. **Lot 09** documents privés + antivirus.
11. **Lot 10** interventions/rapports/attestation/hors-ligne.
12. **FE06/FE10** tickets, contrats, revue des rapports.
13. **Lots 11–14** notifications, SLA, performance, production.

### Règle de travail

- Un lot/tranche vérifiable à la fois.
- Ne pas démarrer le lot suivant automatiquement.
- Si une règle produit manque, avancer sur la partie indépendante et poser une question ciblée ; ne pas inventer une règle financière ou une habilitation.
- Ne pas annoncer un build/test/intégration réussis sans les avoir exécutés.
- Séparer dans les comptes rendus : prévu, implémenté, vérifié, non vérifié.

---

## 16. Annexe — Fichiers clés

### Backend

| Fichier | Rôle |
|---|---|
| `backend/pom.xml` | Boot 4.1.2, Java 25, dépendances. |
| `backend/README-dev.md` | Lancement, infra, contrat HTTP, tests. |
| `backend/docs/plan-lots.md` | Plan et contrats des lots. |
| `backend/docs/lot-07-missions.md` | Contrat missions/découverte. |
| `backend/docs/preuves/lot-07-verifications.md` | Preuves et limites du lot 07. |
| `backend/openapi/maintenance-api.json` | Contrat OpenAPI 3.1.0 v0.9.0 (125 chemins, 95 schémas). |
| `backend/src/main/resources/db/migration/V1..V20` | Migrations Flyway. |
| `.../features/missions/api/MissionController.java` | API admin missions. |
| `.../features/missions/api/MissionDiscoveryController.java` | API mobile découverte. |
| `.../features/missions/infrastructure/JdbcMissionDiscovery.java` | SQL `PUBLISHED` + `window_end > now`. |
| `.../features/missions/domain/Mission.java` | Domaine mission, `requirePublishable`. |
| `.../features/identity/...` | Auth web/mobile, MFA, Google. |
| `.../features/clients/...` | Invitations, onboarding, comptes. |
| `.../features/technicians/...` | Dossier technicien, CV. |
| `.../features/assets/...` | Sites, équipements, habilitations. |
| `.../features/contracts/...` | Contrats, calendriers, SLA. |
| `.../features/tickets/...` | Tickets, propositions, cycle. |

### Frontend

| Fichier | Rôle |
|---|---|
| `worldtech-front/app/package.json` | Scripts, versions, engines. |
| `worldtech-front/app/proxy.conf.json` | Proxy `/api` vers 18080. |
| `worldtech-front/app/public/runtime-config.json` | Config publique (API, Google off). |
| `worldtech-front/app/src/app/app.routes.ts` | Routes publiques/privées. |
| `worldtech-front/app/src/app/features/admin/admin.routes.ts` | Routes admin. |
| `worldtech-front/app/src/app/features/admin/admin-entry.ts` | Tableau de bord admin. |
| `.../admin/missions/admin-missions-page.ts` et `.html` | Backoffice missions. |
| `.../admin/missions/mission-status.ts` et `.spec.ts` | Règle expirées + tests. |
| `.../admin/missions/admin-mission-api.ts` | API missions admin. |
| `.../admin/technicians/admin-technicians-page.ts` | Décisions techniciens. |
| `.../admin/clients/admin-clients-page.ts` | Comptes/admissions clients. |
| `.../admin/directory/admin-directory-api.ts` | API admissions/CV. |
| `.../features/auth/*` | Connexion, MFA, reset, session. |
| `.../core/auth/*` | Session, CSRF, gardes, API identité. |
| `.../shared/ui/*` | Composants partagés. |
| `.../api/generated/*` | Types générés (ne pas éditer). |
| `worldtech-front/SUIVI_DES_LOTS.md` | Suivi officiel (incomplet). |
| `worldtech-front/docs/ARBITRAGES.md` | Décisions ouvertes. |

### Mobile

| Fichier | Rôle |
|---|---|
| `worldtech-mobile/lib/main.dart` | Routes et bootstrap. |
| `.../lib/data/api_config.dart` | URL backend (18080 / 10.0.2.2). |
| `.../lib/data/mobile_api.dart` | Client HTTP mobile. |
| `.../lib/data/mobile_models.dart` | Modèles, `AccountView.isActiveTechnician`, `MissionSummary`. |
| `.../lib/data/session_store.dart` | Stockage sécurisé des jetons. |
| `.../lib/controllers/session_controller.dart` | Session, login/refresh/logout, `canDiscover`, dossier. |
| `.../lib/screens/login_screen.dart` | Connexion. |
| `.../lib/screens/signup_screen.dart` | Inscription technicien. |
| `.../lib/screens/onboarding_screen.dart` | Présentation. |
| `.../lib/screens/missions_screen.dart` | Découverte et liste des missions. |
| `.../lib/screens/technician_profile_screen.dart` | Dossier, CV, soumission. |
| `.../lib/theme/*` | Thème et couleurs. |
| `.../lib/widgets/*` | Composants UI. |
| `worldtech-mobile/test/*` | 7 fichiers de tests. |

---

## 17. Checklist de reprise pour le nouvel agent

- [ ] J'ai lu ce document et le cahier des charges.
- [ ] J'ai vérifié `git status` et identifié les modifications non commitées.
- [ ] J'ai vérifié les services : backend 18080, front 4200, DB 5433, Mailpit 1125/8125.
- [ ] J'ai vérifié l'état des missions (`window_end` vs `now`) et des comptes techniciens.
- [ ] J'ai confirmé quel sous-projet est concerné par la demande.
- [ ] Je n'ai pas inventé de règle métier, de credential ou de secret.
- [ ] Je n'ai pas modifié les fichiers générés ni les migrations appliquées.
- [ ] J'ai exécuté les vérifications adaptées et noté ce qui n'a pas été exécuté.
- [ ] J'ai mis à jour la documentation de preuve du lot concerné.

---

_Fin de la note de passation._
