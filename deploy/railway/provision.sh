#!/usr/bin/env bash
# Create (or repair) the personal Ruliad project on Railway.
# Requires: railway login  (run in your own terminal — browser auth)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

if ! railway whoami >/dev/null 2>&1; then
  cat >&2 <<'EOF'
Railway CLI is not logged in.

In a terminal on this machine run:

  railway login

Complete the browser prompt, then re-run:

  ./deploy/railway/provision.sh
EOF
  exit 1
fi

echo "logged in as $(railway whoami)"

if [[ ! -f "$ROOT/.railway/config.json" ]] && [[ ! -f "$ROOT/railway.toml" ]]; then
  echo "creating project ruliad"
  railway init -n ruliad -y 2>/dev/null || railway init -n ruliad
fi

# Postgres plugin (superuser — Gel requires this)
if ! railway status --json 2>/dev/null | grep -qi postgres; then
  echo "adding Postgres"
  railway add --database postgres -y 2>/dev/null || railway add --database postgres
fi

echo "adding gel service (image geldata/gel:7)"
railway add --service gel --image geldata/gel:7 \
  --variables "GEL_SERVER_TLS_CERT_MODE=generate_self_signed" \
  --variables "GEL_SERVER_HTTP_ENDPOINT_SECURITY=optional" \
  --variables "GEL_SERVER_ADMIN_UI=disabled" \
  --variables "GEL_SERVER_SECURITY=strict" \
  -y 2>/dev/null || true

echo "adding api service"
railway add --service api -y 2>/dev/null || true

GEL_PW="$(openssl rand -hex 24)"
SESSION="$(openssl rand -hex 32)"
INTERNAL="$(openssl rand -hex 32)"

# Reference the plugin DATABASE_URL via Railway interpolation on gel + api.
# If interpolation is rejected by the CLI, set these in the dashboard after first deploy.
echo "setting gel variables"
railway variable set \
  --service gel --skip-deploys \
  "GEL_SERVER_PASSWORD=${GEL_PW}" \
  'GEL_SERVER_BACKEND_DSN=${{Postgres.DATABASE_URL}}' \
  "GEL_SERVER_TLS_CERT_MODE=generate_self_signed" \
  "GEL_SERVER_HTTP_ENDPOINT_SECURITY=optional" \
  || true

echo "setting api variables"
railway variable set \
  --service api --skip-deploys \
  "RULIAD_SESSION_SECRET=${SESSION}" \
  "RULIAD_INTERNAL_SECRET=${INTERNAL}" \
  "GEL_CLIENT_TLS_SECURITY=insecure" \
  "RULIAD_CHAT_PROVIDER=auto" \
  "RAILWAY_DOCKERFILE_PATH=deploy/railway/Dockerfile.api" \
  "GEL_DSN=gel://admin:${GEL_PW}@gel.railway.internal:5656/main" \
  'RULIAD_PG_URL=${{Postgres.DATABASE_URL}}' \
  || true

echo "generating public domain on api"
railway domain -s api -p 8090 || railway domain -s api || true

cat <<'EOF'

Next:
  1. In the Railway dashboard, on Postgres, create a second database named ruliad
     (or leave PGBoss on the same DB as Gel — default of this script).
  2. On service "gel": attach a volume at /etc/ssl/gel (TLS cert persistence).
  3. Confirm GEL_SERVER_BACKEND_DSN = ${{Postgres.DATABASE_URL}}
  4. Deploy API from this repo:

       railway up -s api --detach -d .

  5. Watch logs:

       railway logs -s gel
       railway logs -s api

  6. For GitHub Actions, create a project token and set repo secret RAILWAY_TOKEN.

See docs/runbooks/ruliad-prod.md
EOF
