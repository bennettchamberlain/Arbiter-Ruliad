# Arbiter Ruliad — current stack and architecture

This is the **live** platform. Vision and vocabulary:
[vision.md](vision.md). Engineering path map: [ruliad.md](ruliad.md).

**Normative layering (always):**
[architecture-chain.md](architecture-chain.md) —
UI ↔ BLOC ↔ Repository ↔ API client ↔ Dart server ↔ Gel/jobs/vectors/cloud
(with healthchecks on every rented plane). New work follows that chain.

The repo still contains a large **legacy CI-Server** tree (`backend/`,
`frontend/`, root `Makefile` / yarn / docker-compose for that era). That
layout is documented in the root [`ARCHITECTURE.md`](../ARCHITECTURE.md)
and `docs/architecture/`. Do not treat those as the product you run for
Ruliad unless you are maintaining that legacy surface.

---

## What you run today

```text
                    ┌─────────────────────────────┐
                    │  Flutter client (app/)       │
                    │  chat · timeline · memory    │
                    │  connectors · jobs · voice   │
                    └─────────────┬───────────────┘
                                  │ HTTP session / API key
                    ┌─────────────▼───────────────┐
                    │  ruliad-api (server/ruliad)  │
                    │  Dart · shelf               │
                    │  auth · chat harness · jobs │
                    │  One bridge · embeddings    │
                    └─┬───────────┬───────────┬───┘
                      │           │           │
           named EdgeQL│    Postgres│    optional│
                      │    (PGBoss)│           │
            ┌─────────▼──┐  ┌─────▼────┐  ┌───▼──────────────┐
            │ Napalm/Gel │  │ PGBoss   │  │ ruliad_voice     │
            │ schema/    │  │ jobs Q   │  │ Python sidecar   │
            │ graph+vec  │  │          │  │ STT / talk / WS  │
            └────────────┘  └──────────┘  └──────────────────┘

        Cloud planes (optional, rented):
        Parasail (chat/embed) · You.com (search) · withone.ai (OAuth apps)
        MCP hosts (Cursor, etc.) share the same contracts
```

**Thesis:** Napalm holds the world-graph substrate. The Dart API is the
umbrella agent host. Flutter is one observer surface. Cloud is horsepower,
not the source of truth.

---

## Stack (live)

| Layer | Tech | Role |
|-------|------|------|
| Client | Flutter 3.47+, bloc, shadcn_ui | Human UI: chat, timeline, memory, tools, jobs |
| API | Dart 3.13+, shelf, gel client | Sessions, chat turn loop, tools, admin, One routes |
| Jobs | `ruliad_jobs` + Postgres PGBoss 10 | Embed, dream, sync, python sidecars |
| Schema | Gel/EdgeQL in `schema/` | Types, policies, named queries |
| Database | Napalm v2 (Gel fork) / Gel 7 + Postgres | Graph, access policies, pgvector, files |
| Voice | Python FastAPI-ish sidecar `server/ruliad_voice` | PersonaPlex / whisper / brain tools |
| Connect | Node `connect/` (`@withone/connect`) | User grants for Gmail/Calendar/GitHub |
| ETL | Python `etl/` | Pull through One → upsert into graph |
| Swarm | Python `swarm/` | Weaver experiments (Parasail + You.com) |
| Evals | Dart `evals/chat` | Second client against the shared server |

**Shared Dart packages**

- `ruliad_models` — domain types
- `ruliad_api_client` — HTTP client (one command ↔ one route)
- `ruliad_repository` — client repositories (compound use-cases for blocs)
- `ruliad_jobs` — queue + runner

**Env prefix:** `RULIAD_*` (API URL, session secret, PG URL, chat provider, …).

**App id:** `com.arbiter.ruliad`.

---

## API surface (conceptual)

The Dart process (`RuliadApp`) is a thin HTTP edge over named queries and
host tools. Callers:

1. Flutter with a session token (`/auth/signin`)
2. Machines with `sk_…` API keys
3. `/chat` turn loop — OpenRouter / Gemini / Parasail / Ollama, with host
   tools (memory, graph, You.com, connectors) executed on this process

Major domains in `server/ruliad/lib/src/`:

| Area | Responsibility |
|------|----------------|
| `auth/` | Password, session token, API key |
| `chat/` | Turn loop, tools, senses, prefs, graphs |
| `harness/` | Agent harness around a turn |
| `jobs/` | Embed, dream, sync pace, job mirror, python jobs |
| `graph/` | Conclusions / weave blocks |
| `one/` | Catalog, extract, connect done page |
| `timeline/` | User timeline write/summary |
| `voice/` | Sidecar supervisor |
| `desk/`, `vault/`, `library/` | Computer desk, encrypted vault, library store |
| `embeddings.dart`, `parasail_embeddings.dart` | Local + cloud vectors |

Schema contract lives in `schema/dbschema/default.gel` and
`schema/queries/*.edgeql` — not in ORM entities.

---

## Client surface (conceptual)

Flutter `app/lib/` feature folders:

| Folder | Role |
|--------|------|
| `chat/` | Sessions, streaming turn, GenUI parts, voice cubit, composer |
| `home/` | Shell: Grok-like spans (stack / rail / split / desk) |
| `memory/`, `jobs/`, `tools/` | Facet pages |
| `graph/` | Ontology / weave view |
| `one/` | Connect callback forwarder |
| `ui/` | Chrome, field mark (`RuliadCloud`), glass, spans |
| `config/`, `session/`, `sign_in/` | Server URL, auth, settings |

Breakpoints: `app/lib/ui/span.dart` — `RuliadSpan` { stack, rail, split, desk }.

---

## Data and policy

Two layers (see [ruliad.md](ruliad.md)):

1. **Row gate — Napalm policies** (tier, consent, block, sensitive).
2. **Answer shape — API** (disclosure ladder for cross-person asks).

Vectors: local embeddings and Parasail cloud embeddings as first-class
columns. Files stay with their nodes.

---

## Legacy vs live (repo hygiene)

| Live (prefer) | Legacy (still in tree) |
|---------------|-------------------------|
| `schema/`, `server/ruliad*`, `app/`, `packages/ruliad_*` | `backend/`, `frontend/` |
| `connect/`, `etl/`, `swarm/`, `evals/` | Root yarn/Nest/React CI-Server workflows |
| `docs/vision.md`, `docs/ruliad.md`, this file | `docs/architecture/*` CI-Server design, old jobs GraphQL docs |
| `README.md` (Ruliad) | Root `ARCHITECTURE.md` / `CLAUDE.md` bodies (legacy CI-Server; banners point here) |

Organization rule going forward: **new work lands in the live column.**
Legacy moves or deletions are explicit follow-ups, not silent rewrites.

---

## Related docs

- [architecture-chain.md](architecture-chain.md) — **normative** hop-by-hop rules
- [vision.md](vision.md) — ultimate object / singularity framing
- [ruliad.md](ruliad.md) — runbook-style path map
- [../README.md](../README.md) — how to run
- [../ARCHITECTURE.md](../ARCHITECTURE.md) — legacy CI-Server repo shape
