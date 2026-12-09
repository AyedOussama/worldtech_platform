# Lancement local avec Docker

Un seul `docker compose` démarre la base, Mailpit, le backend et le frontend. Seul Docker Desktop est nécessaire : JDK 25 et Node 26 sont utilisés à l'intérieur des images.

> Développement local uniquement. La production reste décrite par `backend/Dockerfile` et `backend/README-dev.md` (migrations séparées, profil `prod`, TLS).

## Services

| Service | Image / build | Adresse sur le poste |
|---|---|---|
| `frontend` | `worldtech-front/app/Dockerfile` (build Angular + nginx) | http://localhost:4200 |
| `backend` | `backend/Dockerfile.local` (build Maven + JRE 25, profil `dev`) | http://127.0.0.1:18080 (`/health`) |
| `db` | PostgreSQL 18 + PostGIS 3.6 | `127.0.0.1:5433` |
| `mailpit` | Capture des e-mails | SMTP `127.0.0.1:1125`, interface http://127.0.0.1:8125 |

Le frontend relaie `/api/web/v1` vers le backend (même origine, cookie de session et CSRF inchangés). L'application mobile appelle directement le backend sur le port 18080.

## Prérequis : les secrets

Les mots de passe ne sont pas dans le dépôt. Ils sont générés une fois par `backend/scripts/init-dev.py` dans un dossier privé :

- Windows : `%LOCALAPPDATA%\maintenance-api\dev\.local\secrets` (utilisé automatiquement) ;
- Linux/macOS : définir `MAINT_LOCAL_DIR` (voir `.env.example`).

Sur un poste neuf, depuis `backend/` : `python -B scripts/init-dev.py`. Ne jamais remplacer ces fichiers si un volume de base existe déjà : les rôles SQL ont été créés avec ces mots de passe.

## Commandes

Depuis la racine `worldtech_platform/` :

```powershell
docker compose up -d --build     # premier lancement : plusieurs minutes (dépendances Maven et npm)
docker compose ps                # attendre "healthy" sur db et backend
docker compose logs -f backend   # suivre le démarrage et les migrations Flyway
```

Après une modification du code : `docker compose up -d --build backend` ou `docker compose up -d --build frontend`.

Arrêter sans perdre les données : `docker compose stop`.

**Ne jamais lancer `docker compose down -v`** : cela supprime le volume `maintenance-dev_db_data` et toutes les données.

## À savoir

- Le projet Compose s'appelle `maintenance-dev`, comme `backend/infra/compose.dev.yaml`. Le volume de base existant est donc réutilisé, avec ses données de démo. Les deux fichiers définissent `db` et `mailpit` : n'en utilisez qu'un à la fois.
- Les ports se changent par variables (`WORLDTECH_WEB_PORT`, `WORLDTECH_API_PORT`, etc.), voir `.env.example`.
- Le port 4200 est aussi celui de `npm start`. Pour utiliser les deux en même temps, définissez par exemple `WORLDTECH_WEB_PORT=4300`.
- Les tests ne sont pas exécutés dans les images. Ils restent lancés avec `mvnw verify`, `npm run check` et `flutter test`.
- Garage (stockage objet, lot 09) n'est pas inclus.
