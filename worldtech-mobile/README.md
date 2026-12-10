# WorldTech — application mobile technicien

Application Flutter pour les techniciens WorldTech : missions, profil et dossier
de candidature.

## Lancer

```powershell
flutter pub get
flutter run
```

## Vérifier

```powershell
flutter analyze
flutter test
```

## Candidatures et affectations (lot 08)

Vérifié localement le 09/12/2026 contre le backend Spring réel (Docker).

- **Candidater** : « Voir et candidater » ouvre la fiche de la mission avec ses
  conditions (montants HT, révision). La candidature porte sur cette révision ;
  si l'ADMIN l'a changée entre-temps, le serveur refuse (409) et la liste est
  rechargée. Retrait possible tant que le technicien n'est pas retenu.
- **Mes missions** (icône de la barre du haut, ou « Mes missions » dans la
  colonne de gauche sur grand écran) :
  - réservations à confirmer, avec échéance et temps restant ;
  - conditions en vigueur ;
  - confirmation, toujours sur la révision courante, et refus définitif ;
  - missions planifiées avec les conditions acceptées, figées ;
  - candidatures en cours et historique.
- **Alerte** : une réservation en attente s'affiche en tête de l'écran des
  missions.
- **Commandes idempotentes** : chaque commande envoie un `Idempotency-Key`.
  - Si le résultat est inconnu (coupure réseau ou 5xx), la même clé est
    réutilisée au nouvel essai : la commande n'est pas appliquée deux fois.
  - Toute réponse définitive efface la clé.
  - Un retrait efface aussi la clé d'une candidature restée en suspens, pour
    qu'une nouvelle candidature soumette vraiment.
- **Limites** :
  - aucune notification (sélection, échéance proche) : le technicien doit
    ouvrir l'application ;
  - le compte à rebours est indicatif, l'échéance est contrôlée par le
    serveur ;
  - l'historique affiche les 100 éléments les plus récents ;
  - l'adresse exacte et les contacts du site ne sont jamais affichés.

## Identité visuelle

Le logo officiel du frontend est repris dans `assets/images/branding/` :

- `worldtech_logo_dark.png` pour les fonds clairs ;
- `worldtech_logo_light.png` pour les fonds sombres.

Les fichiers ont été détourés, réduits à 840 px de large et sont décodés à la
taille réelle de l'écran (`cacheWidth`), afin de limiter la mémoire graphique.
Les icônes Android, iOS et web sont générées à partir du même emblème.

## Build Android

```powershell
flutter build apk --release --split-per-abi
```

Les APK par architecture évitent d'embarquer les trois moteurs natifs dans un
seul fichier.
