# Oracle Always Free — personal Ruliad prod

Native systemd stack (no Docker): Postgres 17 + Gel 7 + Dart API + Caddy.

Full operator guide: [`docs/runbooks/ruliad-prod.md`](../../docs/runbooks/ruliad-prod.md)

| File | Role |
|------|------|
| `cloud-init.yaml` | First-boot packages, users, UFW |
| `bootstrap.sh` | Install Gel/Dart/Caddy, DBs, migrate, compile API |
| `deploy.sh` | Pull SHA, migrate, rebuild, restart (CI) |
| `backup.sh` | `pg_dump -Fc` for `gel` + `ruliad` |
| `env.example` | Template for `/etc/ruliad/env` |
| `systemd/` | `gel-ruliad` + `ruliad-api` units |
| `Caddyfile` | Public HTTPS → `:8090` |
| `cloudflared.example.yml` | Optional Tunnel instead of Caddy |
