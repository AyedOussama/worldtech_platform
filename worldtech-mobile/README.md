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
