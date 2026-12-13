# Arbiter Ruliad

The umbrella platform under **Arbiter** (`arbiterpm.com`): a living substrate
for the world’s information, and the agent/repo that can touch the projects
and data sources in this space.

Ruliad is not a personal-memory product first. It is infrastructure —
graph, policies, vectors, jobs, chat, voice, connectors — so information is
**leveraged**, not only recalled. Personal desks, verticals, and other
Arbiter facets sit on top.

Vision, vocabulary (ruliad, lattice, manifold, multiway, branchial, field,
plenum, …), and the ultimate-object framing:
**[docs/vision.md](docs/vision.md)**.

**Architecture (normative):** one hop at a time —
UI ↔ BLOC ↔ Repository ↔ API client ↔ Dart server ↔ Gel / jobs / vectors /
cloud (every rented plane has a healthcheck). Full diagram and rules:
**[docs/architecture-chain.md](docs/architecture-chain.md)**. Stack inventory:
**[docs/architecture-current.md](docs/architecture-current.md)**.

Memento mori still applies to the human day. The platform’s horizon is
larger: make more of the world addressable and usable by one substrate.

## Why it is split this way

**On prem, by default.** The corpus, people, places, grants, and graph live
in Napalm (Gel on Postgres). Access control is in the schema. If the box is
closed, the private store is closed.

**Cloud, on purpose.** Parasail for heavy chat/embeddings. You.com for live
web grounding. withone.ai for Gmail, Calendar, GitHub without Ruliad holding
those OAuth tokens. MCP so the same tools appear in Cursor and other hosts.

You keep the source of truth. You rent the horsepower.

## Napalm

Napalm is the database layer: Firebase-like access instinct written into a
Postgres graph (Gel). `current_person` is set on the connection; nested
walks are filtered by type policies. Vectors sit next to rows. Files stay
with the nodes they belong to.

That is how deep traversal stays thinkable — and how an umbrella agent can
ask for structure instead of pasting ad-hoc SQL into a prompt.

## GenUI

Agent tools return typed trees (cards, lists, search hits, graph edges) the
Flutter client draws. The model can talk; the screen can show the structure
it used.

## Cloud planes

### You.com

Grounding, not a second brain. Search and MCP as documented in
`.env.example` and the chat `web_search` tool.

### withone.ai

Connectors without becoming an OAuth shop. The `connect/` sidecar and
`/one/*` routes store grant pointers; tokens stay at One. ETL workers pull
through One into the graph.

### Parasail

Serverless inference and embeddings when local Ollama is the wrong cost
curve. `RULIAD_CHAT_PROVIDER=auto` prefers Parasail, then Ollama.

### MCP and plugins

`.cursor/mcp.json` and `.agents/skills` share You.com / One contracts with
editor agents. Ruliad is meant to be the hub those agents stand on.

## Layout

```
docs/       Vision + architecture-chain (start here) + stack map
schema/     Napalm / Gel schema, policies, named EdgeQL
server/     Dart API (edge → server repos → clients/DB), voice sidecar
app/        Flutter UI + BLOC (talks to repositories only)
packages/   ruliad_models, ruliad_api_client, ruliad_repository, ruliad_jobs
connect/    withone.ai Connect sidecar
etl/        One → graph workers
swarm/      Weaver (Parasail + You.com)
deploy/     Personal prod (Railway) — see docs/runbooks/ruliad-prod.md
```

Older trees under `frontend/` and `backend/` remain until rewritten. The
product path is schema / server / Flutter above.

**Personal prod:** Railway (Postgres plugin + Gel 7 container + Dart API).
Runbook and CI:
[`docs/runbooks/ruliad-prod.md`](docs/runbooks/ruliad-prod.md),
[`deploy/railway/`](deploy/railway/),
[`.github/workflows/ruliad-prod.yml`](.github/workflows/ruliad-prod.yml).

## Run

```sh
cp .env.example .env
# fill YDC_API_KEY, PARASAIL_API_KEY, ONE_* if you want those planes

set -a && source .env && set +a
export HACKATHON_ROOT="$PWD"
export RULIAD_PYTHON="$PWD/.venv/bin/python"
export RULIAD_QUERIES_DIR="$PWD/schema/queries"
export RULIAD_PORT=8090
cd server/ruliad && dart run bin/main.dart
```

Flutter talks to `http://localhost:8090` on the same machine, or the Mac’s
Tailscale/LAN address from a phone. Handle `ruliad`, password `ruliad-admin`
on a fresh local box.

```sh
cd app
flutter run -t lib/main_development.dart --flavor development
```

PersonaVoice is optional. If the sidecar is down, chat still types.

## What stays yours

Keys in `.env` are not committed. Session tokens are yours. One’s OAuth
tokens are One’s. Napalm policies decide who can read a nested walk —
including you asking your own agent. That is the product: a substrate that
can go deep without going public.

## License

MIT. Copyright Bennett Chamberlain, 2026.
