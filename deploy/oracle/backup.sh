#!/usr/bin/env bash
# Nightly dump of the Postgres cluster (Gel backend + PGBoss).
# Gel data lives in the `gel` database when GEL_SERVER_BACKEND_DSN is set.
set -euo pipefail

STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
OUT_DIR="${RULIAD_BACKUP_DIR:-/var/backups/ruliad}"
KEEP_DAYS="${RULIAD_BACKUP_KEEP_DAYS:-14}"
mkdir -p "$OUT_DIR"

dump_one() {
  local db="$1"
  local file="$OUT_DIR/${db}-${STAMP}.dump"
  sudo -u postgres pg_dump -Fc --dbname="$db" -f "$file"
  chmod 600 "$file"
  printf '%s\n' "$file"
}

dump_one gel
dump_one ruliad

# Optional: push to OCI Object Storage when oci CLI + bucket are configured.
if [[ -n "${RULIAD_BACKUP_OCI_URI:-}" ]] && command -v oci >/dev/null 2>&1; then
  for f in "$OUT_DIR"/gel-"$STAMP".dump "$OUT_DIR"/ruliad-"$STAMP".dump; do
    oci os object put --file "$f" --name "ruliad/$(basename "$f")" \
      --force ${RULIAD_BACKUP_OCI_ARGS:-} || true
  done
fi

find "$OUT_DIR" -type f -name '*.dump' -mtime "+$KEEP_DAYS" -delete
ls -lh "$OUT_DIR"/*-"$STAMP".dump
