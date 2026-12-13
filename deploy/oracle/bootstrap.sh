#!/usr/bin/env bash
# One-time (or repair) bootstrap for Oracle Always Free personal prod.
# Run as root on the VM after the repo is at /opt/ruliad.
set -euo pipefail

ROOT="${RULIAD_ROOT:-/opt/ruliad}"
DEPLOY="$ROOT/deploy/oracle"
ENV_FILE="${RULIAD_ENV_FILE:-/etc/ruliad/env}"
ARCH="$(uname -m)"

log() { printf '[bootstrap] %s\n' "$*"; }
die() { printf '[bootstrap] ERROR: %s\n' "$*" >&2; exit 1; }

[[ "$(id -u)" -eq 0 ]] || die "run as root (sudo $0)"
[[ -d "$DEPLOY" ]] || die "missing $DEPLOY — clone the repo to $ROOT first"

mkdir -p /etc/ruliad /etc/ssl/gel /opt/gel/bin /opt/ruliad/bin /var/lib/ruliad/data /var/backups/ruliad
id gel &>/dev/null || useradd --system --home /var/lib/gel --shell /usr/sbin/nologin gel
id ruliad &>/dev/null || useradd --system --home /var/lib/ruliad --shell /usr/sbin/nologin ruliad
chown -R gel:gel /var/lib/gel /etc/ssl/gel
chown -R ruliad:ruliad /var/lib/ruliad
chmod 0750 /etc/ssl/gel

# --- Postgres 17 (PGDG) -------------------------------------------------------
if ! command -v psql >/dev/null 2>&1 || ! psql --version | grep -q ' 17'; then
  log "installing PostgreSQL 17"
  install -d /usr/share/postgresql-common/pgdg
  curl -fsSL -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc \
    https://www.postgresql.org/media/keys/ACCC4CF8.asc
  . /etc/os-release
  echo "deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.asc] https://apt.postgresql.org/pub/repos/apt ${VERSION_CODENAME}-pgdg main" \
    >/etc/apt/sources.list.d/pgdg.list
  apt-get update -y
  apt-get install -y postgresql-17
fi
systemctl enable --now postgresql

# --- Dart SDK (ARM64 / x64) ---------------------------------------------------
if ! command -v dart >/dev/null 2>&1; then
  log "installing Dart SDK"
  apt-get install -y apt-transport-https wget gnupg
  wget -qO- https://dl-ssl.google.com/linux/linux_signing_key.pub \
    | gpg --dearmor -o /usr/share/keyrings/dart.gpg
  echo 'deb [signed-by=/usr/share/keyrings/dart.gpg arch=amd64,arm64] https://storage.googleapis.com/download.dartlang.org/linux/debian stable main' \
    >/etc/apt/sources.list.d/dart_stable.list
  apt-get update -y
  apt-get install -y dart
fi
dart --version

# --- Gel CLI + server 7 -------------------------------------------------------
install_gel_cli() {
  if command -v gel >/dev/null 2>&1; then
    return 0
  fi
  log "installing Gel CLI"
  curl -fsSL https://www.geldata.com/sh | sh -s -- -y
  # shell installer drops into ~/.local; link for root + ruliad
  if [[ -x "$HOME/.local/bin/gel" ]]; then
    ln -sfn "$HOME/.local/bin/gel" /usr/local/bin/gel
  fi
  command -v gel >/dev/null || die "gel CLI not on PATH after install"
}

install_gel_server() {
  if [[ -x /opt/gel/bin/gel-server ]]; then
    return 0
  fi
  log "installing gel-server 7 (native tarball)"
  case "$ARCH" in
    aarch64|arm64)
      URL="https://packages.edgedb.com/archive/aarch64-unknown-linux-gnu/gel-server-7.1+3e1ee05.tar.zst"
      ;;
    x86_64|amd64)
      URL="https://packages.edgedb.com/archive/x86_64-unknown-linux-gnu/gel-server-7.1+ec15259.tar.zst"
      ;;
    *)
      die "unsupported arch $ARCH for gel-server tarball"
      ;;
  esac
  tmp="$(mktemp -d)"
  curl -fsSL "$URL" -o "$tmp/gel-server.tar.zst"
  zstd -d "$tmp/gel-server.tar.zst" -o "$tmp/gel-server.tar"
  tar -xf "$tmp/gel-server.tar" -C "$tmp"
  # Tarball layout: top-level dir with bin/gel-server (or edgedb-server).
  bin="$(find "$tmp" -type f \( -name gel-server -o -name edgedb-server \) | head -1)"
  [[ -n "$bin" ]] || die "gel-server binary missing from tarball"
  install -m 0755 "$bin" /opt/gel/bin/gel-server
  # Companion libs if present next to the binary.
  libdir="$(dirname "$bin")/../lib"
  if [[ -d "$libdir" ]]; then
    mkdir -p /opt/gel/lib
    cp -a "$libdir"/. /opt/gel/lib/
  fi
  rm -rf "$tmp"
  /opt/gel/bin/gel-server --version || true
}

install_gel_cli
install_gel_server

# Prefer apt gel-7 if the repo ever ships it (optional upgrade path).
if apt-cache show gel-7 >/dev/null 2>&1; then
  log "gel-7 apt package available (optional); keeping /opt/gel tarball for now"
fi

# --- Caddy (public HTTPS) -----------------------------------------------------
if ! command -v caddy >/dev/null 2>&1; then
  log "installing Caddy"
  curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' \
    | gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
  curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' \
    | tee /etc/apt/sources.list.d/caddy-stable.list >/dev/null
  apt-get update -y
  apt-get install -y caddy
fi

# --- Env file -----------------------------------------------------------------
if [[ ! -f "$ENV_FILE" ]]; then
  log "creating $ENV_FILE from example"
  PG_PW="$(openssl rand -hex 24)"
  GEL_PW="$(openssl rand -hex 24)"
  PGB_PW="$(openssl rand -hex 24)"
  SESSION="$(openssl rand -hex 32)"
  INTERNAL="$(openssl rand -hex 32)"
  install -m 0600 /dev/null "$ENV_FILE"
  cat >"$ENV_FILE" <<EOF
POSTGRES_SUPERUSER_PASSWORD=${PG_PW}
RULIAD_PG_URL=postgres://ruliad:${PGB_PW}@127.0.0.1:5432/ruliad
GEL_SERVER_BACKEND_DSN=postgresql://postgres:${PG_PW}@127.0.0.1:5432/gel
GEL_SERVER_PASSWORD=${GEL_PW}
GEL_SERVER_TLS_CERT_MODE=generate_self_signed
GEL_SERVER_HTTP_ENDPOINT_SECURITY=optional
GEL_SERVER_ADMIN_UI=disabled
GEL_DSN=gel://admin:${GEL_PW}@127.0.0.1:5656/main
GEL_CLIENT_TLS_SECURITY=no_host_verification
GEL_TLS_CA_FILE=/etc/ruliad/gel-tls.pem
RULIAD_PORT=8090
RULIAD_SESSION_SECRET=${SESSION}
RULIAD_INTERNAL_SECRET=${INTERNAL}
HACKATHON_ROOT=${ROOT}
RULIAD_QUERIES_DIR=${ROOT}/schema/queries
RULIAD_DATA=/var/lib/ruliad/data
RULIAD_CHAT_PROVIDER=auto
RULIAD_PUBLIC_URL=https://ruliad.example.com
EOF
  chmod 600 "$ENV_FILE"
  chown root:root "$ENV_FILE"
  log "wrote secrets to $ENV_FILE — edit RULIAD_PUBLIC_URL and cloud API keys"
else
  log "keeping existing $ENV_FILE"
fi

# shellcheck disable=SC1090
set -a
# shellcheck source=/dev/null
source "$ENV_FILE"
set +a

# --- Postgres roles / DBs -----------------------------------------------------
log "configuring Postgres databases gel + ruliad"
PGB_USER="$(printf '%s' "$RULIAD_PG_URL" | sed -E 's|postgres://([^:]+):.*|\1|')"
PGB_PASS="$(printf '%s' "$RULIAD_PG_URL" | sed -E 's|postgres://[^:]+:([^@]+)@.*|\1|')"
PG_SUPER_PASS="${POSTGRES_SUPERUSER_PASSWORD:?}"

sudo -u postgres psql -v ON_ERROR_STOP=1 <<SQL
DO \$\$
BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = '${PGB_USER}') THEN
    CREATE ROLE ${PGB_USER} LOGIN PASSWORD '${PGB_PASS}';
  ELSE
    ALTER ROLE ${PGB_USER} WITH LOGIN PASSWORD '${PGB_PASS}';
  END IF;
END
\$\$;
ALTER USER postgres WITH PASSWORD '${PG_SUPER_PASS}';
SQL

sudo -u postgres psql -tc "SELECT 1 FROM pg_database WHERE datname='gel'" | grep -q 1 \
  || sudo -u postgres createdb -O postgres gel
sudo -u postgres psql -tc "SELECT 1 FROM pg_database WHERE datname='ruliad'" | grep -q 1 \
  || sudo -u postgres createdb -O "$PGB_USER" ruliad

# Listen locally only — never expose 5432 publicly.
PG_CONF="$(sudo -u postgres psql -Atc 'SHOW config_file')"
if grep -qE "^#?listen_addresses" "$PG_CONF" 2>/dev/null; then
  sed -i "s/^#\?listen_addresses.*/listen_addresses = 'localhost'/" "$PG_CONF"
else
  echo "listen_addresses = 'localhost'" >>"$PG_CONF"
fi
systemctl reload postgresql || systemctl restart postgresql

# --- systemd units ------------------------------------------------------------
log "installing systemd units"
install -m 0644 "$DEPLOY/systemd/gel-ruliad.service" /etc/systemd/system/gel-ruliad.service
install -m 0644 "$DEPLOY/systemd/ruliad-api.service" /etc/systemd/system/ruliad-api.service
systemctl daemon-reload

# Keep the git tree owned by the login/deploy user so `git fetch` works in CI.
# Only runtime dirs belong to service users.
chmod -R a+rX "$ROOT"
mkdir -p "$ROOT/bin"
chown ruliad:ruliad "$ROOT/bin" /var/lib/ruliad

log "starting gel-ruliad"
systemctl enable gel-ruliad
systemctl restart gel-ruliad
for i in $(seq 1 60); do
  if gel --dsn "$GEL_DSN" --tls-security insecure query 'SELECT 1' >/dev/null 2>&1; then
    break
  fi
  sleep 2
  [[ "$i" -eq 60 ]] && die "gel did not become ready"
done
log "gel is up"

# Persist TLS CA for the Dart client (Gel places self-signed files in /etc/ssl/gel
# when BACKEND_DSN is set and datadir is unset).
log "exporting Gel TLS certificate"
if [[ -f /etc/ssl/gel/edbtlscert.pem ]]; then
  cp /etc/ssl/gel/edbtlscert.pem /etc/ruliad/gel-tls.pem
else
  gel --dsn "$GEL_DSN" --tls-security insecure \
    query --output-format json 'SELECT sys::get_tls_certificate()' \
    | jq -r 'if type=="array" then .[0] else . end' >/etc/ruliad/gel-tls.pem
fi
[[ -s /etc/ruliad/gel-tls.pem ]] || die "failed to export Gel TLS cert"
chmod 644 /etc/ruliad/gel-tls.pem
# Allow the API user to read the CA; keep the private key gel-only.
chown root:ruliad /etc/ruliad/gel-tls.pem
chmod 640 /etc/ruliad/gel-tls.pem

# --- Schema migrate + seeds ---------------------------------------------------
log "applying schema migrations"
cd "$ROOT/schema"
GEL_DSN="$GEL_DSN" GEL_CLIENT_TLS_SECURITY=insecure gel migrate
if [[ -d seed ]]; then
  for f in seed/*.edgeql; do
    [[ -f "$f" ]] || continue
    log "seed $f"
    GEL_DSN="$GEL_DSN" GEL_CLIENT_TLS_SECURITY=insecure gel query -f "$f" || true
  done
fi

# --- Build API binary ---------------------------------------------------------
DART_BIN="$(command -v dart)"
[[ -x "$DART_BIN" ]] || die "dart not found"
log "compiling ruliad_api with $DART_BIN"
# Compile as root (or the bootstrap operator); install the binary for the service user.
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

log "starting ruliad-api"
systemctl enable ruliad-api
systemctl restart ruliad-api
sleep 2
curl -sf "http://127.0.0.1:${RULIAD_PORT:-8090}/health" | jq . || die "API health failed"

# --- Caddy --------------------------------------------------------------------
if [[ -f "$DEPLOY/Caddyfile" ]]; then
  install -m 0644 "$DEPLOY/Caddyfile" /etc/caddy/Caddyfile
  mkdir -p /var/log/caddy
  systemctl enable --now caddy
  systemctl reload caddy || systemctl restart caddy
fi

# --- Nightly backup timer -----------------------------------------------------
install -m 0755 "$DEPLOY/backup.sh" /usr/local/sbin/ruliad-backup
cat >/etc/systemd/system/ruliad-backup.service <<'UNIT'
[Unit]
Description=Ruliad Postgres dump
[Service]
Type=oneshot
EnvironmentFile=-/etc/ruliad/env
ExecStart=/usr/local/sbin/ruliad-backup
UNIT
cat >/etc/systemd/system/ruliad-backup.timer <<'UNIT'
[Unit]
Description=Nightly Ruliad backup
[Timer]
OnCalendar=*-*-* 05:15:00
Persistent=true
[Install]
WantedBy=timers.target
UNIT
systemctl daemon-reload
systemctl enable --now ruliad-backup.timer

rm -f /etc/ruliad/cloud-init-ready
log "bootstrap complete"
log "sign in: handle ruliad / password ruliad-admin (change after first login)"
log "edit $ENV_FILE (RULIAD_PUBLIC_URL, API keys), then: systemctl restart ruliad-api"
log "point DNS at this VM or switch to Cloudflare Tunnel — see docs/runbooks/ruliad-prod.md"
