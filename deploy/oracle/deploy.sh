#!/usr/bin/env bash
# Idempotent deploy on the prod VM. Called by GitHub Actions over SSH, or by hand.
# Usage: sudo /opt/ruliad/deploy/oracle/deploy.sh [git-sha]
set -euo pipefail

ROOT="${RULIAD_ROOT:-/opt/ruliad}"
ENV_FILE="${RULIAD_ENV_FILE:-/etc/ruliad/env}"
SHA="${1:-}"
DART_BIN="$(command -v dart || true)"

log() { printf '[deploy] %s\n' "$*"; }
die() { printf '[deploy] ERROR: %s\n' "$*" >&2; exit 1; }

[[ "$(id -u)" -eq 0 ]] || die "run as root"
[[ -f "$ENV_FILE" ]] || die "missing $ENV_FILE — run bootstrap.sh first"
[[ -d "$ROOT/.git" ]] || die "missing git checkout at $ROOT"

# shellcheck disable=SC1090
set -a
# shellcheck source=/dev/null
source "$ENV_FILE"
set +a

cd "$ROOT"
if [[ -n "$SHA" ]]; then
  log "fetch + checkout $SHA"
  git fetch --prune origin
  git checkout --force "$SHA"
else
  log "pull current branch"
  git pull --ff-only
fi

log "install systemd units (in case they changed)"
install -m 0644 "$ROOT/deploy/oracle/systemd/gel-ruliad.service" /etc/systemd/system/gel-ruliad.service
install -m 0644 "$ROOT/deploy/oracle/systemd/ruliad-api.service" /etc/systemd/system/ruliad-api.service
install -m 0755 "$ROOT/deploy/oracle/backup.sh" /usr/local/sbin/ruliad-backup
if [[ -f "$ROOT/deploy/oracle/Caddyfile" ]]; then
  install -m 0644 "$ROOT/deploy/oracle/Caddyfile" /etc/caddy/Caddyfile
fi
systemctl daemon-reload

log "ensure gel is running"
systemctl enable gel-ruliad
systemctl start gel-ruliad
for i in $(seq 1 45); do
  if gel --dsn "$GEL_DSN" --tls-security insecure query 'SELECT 1' >/dev/null 2>&1; then
    break
  fi
  sleep 2
  [[ "$i" -eq 45 ]] && die "gel not ready"
done

log "gel migrate"
cd "$ROOT/schema"
GEL_DSN="$GEL_DSN" GEL_CLIENT_TLS_SECURITY=insecure gel migrate

[[ -x "$DART_BIN" ]] || die "dart not installed"
log "compile API"
# Do not chown the git tree — the SSH deploy user must keep write access for fetch.
(
  set -e
  cd "$ROOT"
  "$DART_BIN" pub get
  cd "$ROOT/server/ruliad"
  mkdir -p "$ROOT/bin"
  "$DART_BIN" compile exe bin/main.dart -o "$ROOT/bin/ruliad_api"
)
chown ruliad:ruliad "$ROOT/bin/ruliad_api"
chmod 755 "$ROOT/bin/ruliad_api"

log "restart API"
systemctl restart ruliad-api
systemctl is-active --quiet ruliad-api || die "ruliad-api failed to start"

# Prefer public URL when set; fall back to loopback.
HEALTH_URL="${RULIAD_PUBLIC_URL:-http://127.0.0.1:${RULIAD_PORT:-8090}}/health"
HEALTH_URL="${HEALTH_URL%/health}/health"
sleep 2
if ! curl -sf "$HEALTH_URL" >/dev/null; then
  log "public health missed ($HEALTH_URL); trying loopback"
  curl -sf "http://127.0.0.1:${RULIAD_PORT:-8090}/health" | tee /dev/stderr | grep -q '"ok"' \
    || die "health check failed"
fi

if systemctl is-enabled --quiet caddy 2>/dev/null; then
  systemctl reload caddy || systemctl restart caddy
fi

log "deploy ok $(git rev-parse --short HEAD)"
