#!/bin/sh
set -eu
PORT="${RULIAD_PORT:-${PORT:-8090}}"
export RULIAD_PORT="$PORT"
export GEL_CLIENT_TLS_SECURITY="${GEL_CLIENT_TLS_SECURITY:-insecure}"

if [ -n "${GEL_DSN:-}" ]; then
  i=0
  while [ "$i" -lt 60 ]; do
    if gel --dsn "$GEL_DSN" --tls-security insecure query 'SELECT 1' >/dev/null 2>&1; then
      break
    fi
    i=$((i + 1))
    sleep 2
  done
  cd /app/schema
  gel --dsn "$GEL_DSN" --tls-security insecure migrate
fi

exec /app/ruliad_api
