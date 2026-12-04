# Historique
## 1.1.0 — 02 décembre 2026
- Contrat OpenAPI régénéré en `0.9.0` : CV PDF multipart, métadonnées `cv` et téléchargement ADMIN privé.
- Backoffice techniciens : téléchargement du CV PDF via la session ADMIN, affichage du nom, de la taille et de la date de téléversement, action d'historique `CV_UPLOADED`.
- Tests du client API ajoutés pour le détail et le téléchargement `application/pdf` en blob.
- Limite conservée : aucun antivirus ni scan automatique ; le PDF est relu manuellement avant décision.

## 1.0.0 — 10 novembre 2026
- Création du pack frontend Angular pour WorldTech.
- Conservation du périmètre Angular Client/Admin, Flutter Technicien et identité Spring Security.
- Ajout de quinze prompts FE00–FE14 et des spécifications transverses.
- Ajout de modèles de thème, de configuration, de routage et de recette.
- Inclusion du dépôt unslop à la révision indiquée dans THIRD_PARTY_NOTICES.md.
- Vérification documentaire et d'intégrité du pack ; les lots applicatifs restent à réaliser.

