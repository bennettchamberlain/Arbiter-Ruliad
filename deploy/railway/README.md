# Railway — personal Ruliad prod

| File | Role |
|------|------|
| `provision.sh` | `railway init` + Postgres + gel image + api service + env |
| `Dockerfile.api` | Dart compile + Gel CLI migrate on boot |
| `api-entrypoint.sh` | Wait for Gel, `gel migrate`, start API |

Operator guide: [`docs/runbooks/ruliad-prod.md`](../../docs/runbooks/ruliad-prod.md)

```sh
railway login          # required once (browser)
./deploy/railway/provision.sh
railway up -s api --detach
```
