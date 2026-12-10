# FE08 — Candidatures, sélection et suivi de confirmation (backoffice)

9 décembre 2026. **Livré et vérifié localement**, y compris contre le backend Spring réel (BE08, contrat OpenAPI 0.10.0). La confirmation technicien (Flutter) n'est pas incluse. Outils gratuits uniquement ; aucune dépendance ajoutée.

## Résultat

- **Page Missions : nouveaux états.** Une mission peut désormais être publiée, en attente de confirmation (« À confirmer »), planifiée ou expirée, avec six filtres et leurs compteurs. La « prochaine action » est propre à chaque état.
  - Une mission planifiée n'est jamais requalifiée « expirée » par le navigateur. Seul le serveur prononce une expiration.
- **Révisions financières.**
  - Le formulaire de révision reste disponible pendant une réservation. Il prévient alors que le technicien devra confirmer la nouvelle révision.
  - Il disparaît une fois l'affectation confirmée : les conditions acceptées sont figées et l'avenant n'est pas livré.
- **Panneau « Candidatures et affectation »** (`MissionAssignmentsPanel`) :
  - **Comparaison des candidats sur des données réelles uniquement** : nom, ville, compétences déclarées (celles qui correspondent à la mission sont mises en évidence, avec un décompte « x/y compétences demandées »), état de la candidature et révision financière vue (signalée si elle est antérieure). Il n'y a ni score ni classement automatique.
  - **Sélection.** Le délai de confirmation (1–72 h, 24 h par défaut) est contrôlé localement, puis par le serveur. Avant l'envoi, la conséquence est explicite : la mission est **réservée**, retirée de la découverte, l'échéance est bornée au début du créneau, la révision concernée et ses montants sont affichés, et une réservation n'est **pas une affectation**.
  - **Suivi de la réservation.** Le panneau affiche la date de réservation, l'échéance serveur et un compte à rebours, qui n'est qu'une aide d'affichage : une fois l'échéance atteinte, l'interface demande d'actualiser au lieu de déclarer l'expiration. Il indique aussi la révision sélectionnée et avertit si une révision est intervenue depuis la sélection.
  - **Affectation confirmée.** Les conditions acceptées (révision, rémunération, frais) sont affichées, avec la date de confirmation.
  - **Libération motivée** d'une réservation ou d'une affectation confirmée. Le motif est obligatoire (2 000 caractères maximum, sans caractère de contrôle) et la conséquence est expliquée : remise en publication, ou expiration si le créneau a commencé.
  - **Historique** des affectations closes : refusée, expirée ou libérée, avec dates, conditions acceptées et motif.
- **Tableau de bord** : l'indicateur « Missions actives » couvre les missions publiées, réservées et planifiées. Une tâche « Réservations en attente de confirmation » s'ajoute, et chaque mission à venir affiche son état réel.

## Décisions et mécanismes

- **Aucune confirmation depuis Angular.** Aucun endpoint mobile n'est appelé avec la session web. La confirmation apparaît après actualisation, une fois enregistrée par le technicien via l'API mobile.
- **Idempotence et reprise déterministe.** Chaque commande porte `If-Match` (version de mission lue) et `Idempotency-Key`. Après une coupure réseau ou un délai dépassé, la même cible avec la même valeur réutilise **la même clé** : un nouvel essai ne peut ni réserver deux fois ni réserver un autre candidat. Après un refus serveur (409, 412, 400), une nouvelle clé est créée. Aucun nouvel essai automatique.
- **Messages par code serveur** :

  | Code | Cas |
  |---|---|
  | `ASSIGNMENT_VERSION_STALE` | La mission a changé : autre administrateur, révision ou réponse du technicien |
  | `ASSIGNMENT_STATE_CONFLICT` | Mission déjà réservée |
  | `TECHNICIAN_NOT_ELIGIBLE` | Technicien qui n'est plus éligible |
  | `ASSIGNMENT_TERMS_CHANGED` | Conditions financières changées |
  | `ASSIGNMENT_EXPIRED` | Réservation échue |
  | `IDEMPOTENCY_CONFLICT` | Même clé envoyée avec d'autres valeurs |

  Une erreur réseau n'est jamais présentée comme un refus : le message dit que la commande a peut-être été enregistrée et qu'un nouvel essai est sûr.
- **Les boutons ne garantissent pas l'unicité.** Ils sont désactivés pendant une commande, mais seuls le serveur (verrou de mission, index unique partiel, If-Match) garantissent une affectation active unique, et l'interface ne prétend pas le contraire.
- **Arbitrages repris du backend (09/12/2026).**
  - Délai de 24 h, réglable de 1 à 72 h.
  - Retour automatique à « publiée » après un refus, une expiration ou une libération.
  - Révision bloquée après confirmation.
  - Candidature simple, libération par l'admin.
- **Planning.** Le créneau est affiché tel quel ; il n'y a ni glisser-déposer ni déplacement de créneau, donc aucune affectation confirmée n'est modifiée silencieusement.

## Commandes exécutées et résultats

```text
npm run api:generate          → generated, apiVersion 0.10.0 (types régénérés, non édités)
npx ng test --watch=false     → 15 fichiers, 116 tests réussis
npm run check                 → licences, api:verify, lint, typecheck, 116 tests, build production, verify:production : code 0
```

Le build signale deux dépassements de budget de styles antérieurs à FE08 (`application-shell.scss` +74 o, `login-page.scss` +254 o), sous forme d'avertissements.

### Preuves simulées (HttpTestingController + intercepteur réel)

- `assignment-view.spec.ts` couvre :
  - quand la sélection est proposée ;
  - les états de lot 08 et la révisabilité ;
  - la correspondance des compétences (sans casse ni accents) ;
  - le compte à rebours ;
  - les bornes du délai et du motif ;
  - les messages par code.
- `mission-assignments-panel.spec.ts` couvre :
  - la comparaison, puis la conséquence affichée avant la sélection ;
  - l'en-tête `If-Match` avec la version lue, et le double clic bloqué ;
  - un délai dépassé suivi d'un nouvel essai **avec la même clé**, sans faux succès ;
  - 412 puis 409, chacun avec le bon message et une nouvelle clé ;
  - un délai hors bornes refusé sans appel serveur ;
  - le suivi de réservation avec avertissement de révision et aucune commande de confirmation ;
  - la libération : motif obligatoire, puis envoi du motif nettoyé avec la version.

Ces tests ont révélé un défaut corrigé avant livraison : des formulaires sans `[formGroup]` n'émettaient pas `ngSubmit`.

### Preuves contre Spring Boot réel (Docker local, backend 0.10.0)

Script de recette Playwright : admin connecté par mot de passe et MFA dans le navigateur, technicien via l'API mobile réelle. **15/15 contrôles réussis** :

- candidature mobile réelle ;
- **deux sélections concurrentes sur la même version** : une réponse 200 et une 412 `ASSIGNMENT_VERSION_STALE`, une seule affectation active ;
- sélection depuis l'écran, avec une annonce qui distingue réservation et affectation ;
- échéance affichée ; aucune commande de confirmation côté admin ;
- révision pendant la réservation ;
- confirmation technicien sur l'ancienne révision → 409 `ASSIGNMENT_TERMS_CHANGED`, puis confirmation sur la révision courante → 200 ;
- après actualisation : état confirmé et conditions acceptées affichés, formulaire de révision retiré ;
- libération : motif obligatoire, puis mission remise à `PUBLISHED`.

Captures : clair, sombre, ordinateur et téléphone.

## Complément du 10/12/2026 — candidatures sur le tableau de bord

- Le panneau **Candidatures à examiner** s'affiche en pleine largeur sous les indicateurs du tableau de bord ADMIN. Il lit la file `GET /admin/mission-applications/pending` (API 0.11.0), regroupe les candidatures par mission (la plus récemment sollicitée d'abord) et nomme le compte et le site.
- Rafraîchissement automatique toutes les 30 s et au retour sur l'onglet, sans requête quand l'onglet est masqué. Badge **Nouvelle** pendant 10 min pour une candidature arrivée après l'ouverture. Annonce `aria-live` du nombre de nouvelles candidatures. En cas d'échec, la dernière liste reste affichée avec une alerte.
- **Examiner et affecter** ouvre `/admin/missions?account=&site=&mission=` : le compte, le site et la mission sont présélectionnés, puis le panneau des candidatures défile à l'écran et reçoit le focus.
- La liste **À traiter** compte aussi les candidatures à affecter.
- Preuves : `npm run check` vert (125 tests unitaires, dont 9 pour le regroupement et le panneau). Recette réelle (Docker, Spring 0.11.0, candidature envoyée par l'API mobile) : **15/15**. La candidature apparaît en 28 s sans rechargement, le lien ouvre la mission ciblée avec le panneau à l'écran et le focus, aucun débordement à 390 px, et le retrait disparaît de la file.
- Limite : rafraîchissement par interrogation périodique (pas de push serveur) ; 50 candidatures affichées au plus, le reste est signalé.

## Limites

- **Lots manquants.**
  - Pas de confirmation, refus ou candidature côté Flutter dans ce lot.
  - Pas de notification au technicien.
  - Pas d'avenant après confirmation, pas de réaffectation automatique au candidat suivant.
- **Données du compte mobile de test.** Le profil n'a ni nom ni compétences : la recette affiche donc « Technicien sans nom renseigné » et « 0/2 compétences ». C'est l'affichage de repli prévu.
- **Données de recette.** Elles restent dans la base locale : plusieurs missions « Recette FE08 … », sans suppression possible côté runtime. Les réservations laissées par des exécutions interrompues expireront automatiquement à leur échéance.
- **Hors recette.**
  - Expiration réelle par le job : prouvée côté backend (AssignmentsIT), pas rejouée depuis l'écran.
  - Pas de scan axe dédié à ce panneau.
  - Conformité d'accessibilité complète non certifiée.

## Prérequis du lot suivant

L'application Flutter doit consommer les routes technicien : candidature, retrait, liste, confirmation avec la révision courante, refus. Ensuite viennent FE09/BE09 (documents privés).
