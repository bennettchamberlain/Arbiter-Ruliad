# Ruliad personal prod (Railway)

Always-on Gel + Postgres + Dart API on **Railway**. Cloudflare/Vercel are not the database.
Oracle Always Free scripts remain under [`deploy/oracle/`](../../deploy/oracle/) if you want a $0 VM later; they are **not** the current path.

Layout: [`deploy/railway/`](../../deploy/railway/).

```text
Flutter  --HTTPS-->  Railway api  -->  gel (private, bundled PG 17 + volume)
                              \-->  Railway Postgres (PGBoss only)
```

Gel 7.1 cannot bootstrap on Railway’s **Postgres 18** plugin (`UNION` catalog error). The `gel` service therefore runs **its own Postgres 17** on a volume at `/var/lib/gel/data` (`GEL_SERVER_DATADIR=.../cluster` so `lost+found` on the mount is not used as `PGDATA`). The Railway Postgres plugin is only for PGBoss (`RULIAD_PG_URL`).

The Dart API talks to Gel over the **private network** (`gel.railway.internal:5656`). Only the API has a public HTTPS domain.

## Live project

Workspace project **`ruliad`** is linked from this repo (`railway status`). Public API:

`https://api-production-9352e7b8.up.railway.app`

`GET /health` should return `{"ok":true,...}`. Sign-in handle **`ruliad`**, password **`ruliad-admin`** (change it).

## Auth / re-provision

```sh
railway login
./deploy/railway/provision.sh   # only if starting a new project
railway up -s api --detach
```

## Gel + API variables (production)

- `gel`: `GEL_SERVER_PASSWORD`, `GEL_SERVER_TLS_CERT_MODE=generate_self_signed`, `GEL_SERVER_HTTP_ENDPOINT_SECURITY=optional`, `GEL_SERVER_DATADIR=/var/lib/gel/data/cluster`. Do **not** set `GEL_SERVER_BACKEND_DSN` against Railway Postgres 18.
- `api`: `GEL_DSN=gel://admin:<password>@gel.railway.internal:5656/main`, `RULIAD_PG_URL=${{Postgres.DATABASE_URL}}`, `RULIAD_SESSION_SECRET`, `RAILWAY_DOCKERFILE_PATH=deploy/railway/Dockerfile.api`, `GEL_CLIENT_TLS_SECURITY=insecure`

Flutter:

```sh
cd app
flutter run -t lib/main_production.dart --flavor production \
  --dart-define=RULIAD_API_URL=https://api-production-9352e7b8.up.railway.app
```

Default handle/password after first API boot: **`ruliad` / `ruliad-admin`**. Change it.

## Schema

The API image runs `gel migrate` on start ([`deploy/railway/api-entrypoint.sh`](../../deploy/railway/api-entrypoint.sh)) against `schema/`. Seeds (`schema/seed/*.edgeql`) are not auto-applied on Railway; the API `ensureBootstrap` still creates the `ruliad` person. Apply seeds once if you need tier rows:

```sh
railway run -s api -- gel --dsn "$GEL_DSN" --tls-security insecure query -f schema/seed/001_tier_access.edgeql
```

(or `railway ssh -s api`.)

## CI/CD

[`.github/workflows/ruliad-prod.yml`](../../.github/workflows/ruliad-prod.yml)

| Trigger | Effect |
|---------|--------|
| Push `prod` | test → `railway up -s api` |
| Tag `ruliad-prod-*` | same |
| `workflow_dispatch` | same |

Repo secret: **`RAILWAY_TOKEN`** (project token). Optional **`PROD_HEALTH_URL`**.

The token is scoped to this Railway project; it is not an SSH key.

## Backups

Railway Postgres backups are in the plugin UI (point-in-time on paid plans). For a dump you control:

```sh
railway connect Postgres
# or
railway run -s Postgres -- pg_dump -Fc
```

Keep a copy off-platform if the graph matters.

## Cost / scale-to-zero

Do **not** sleep the Gel or API services. Gel cold start is slow; PGBoss jobs only run while the API process is up. Pin both to **always on**. Expect a small monthly Railway bill (compute + Postgres volume), not $0.

## Health

```sh
curl -s https://<api>.up.railway.app/health
railway logs -s api
```

`GET /health` and `GET /api/health` are on the Dart server.

## What we are not using

- Cloudflare D1 / Hyperdrive as the store
- Vercel as the API host
- Oracle VM (scripts kept, unused)
- Voice / Connect sidecars on Railway (add later if needed)
