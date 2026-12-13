# Arbiter Ruliad — the chain (normative)

One thing talks to the next. Nothing skips a hop.

This is the architecture we keep forever for the live platform
(`app/`, `packages/ruliad_*`, `server/ruliad`). Stack inventory lives in
[architecture-current.md](architecture-current.md). Vision:
[vision.md](vision.md).

---

## The chain

```text
┌──────────┐   events / state    ┌──────────┐
│    UI    │ ◄─────────────────► │   BLOC   │
└──────────┘                     └────┬─────┘
                                      │ repository methods only
                                      ▼
                               ┌──────────────┐
                               │  Repository  │  compound use-cases
                               │  (client)    │  = several API calls
                               └──────┬───────┘
                                      │ one command per call
                                      ▼
                               ┌──────────────┐
                               │  API client  │  HTTP verbs to our server
                               └──────┬───────┘
                                      │ session / API key
                                      ▼
┌─────────────────────────────────────────────────────────────────┐
│                     Dart server (ruliad-api)                      │
│  HTTP edge (thin) → Server repository (compound)                  │
│       → third-party API clients  +  Gel/Postgres  +  jobs         │
└─────────────────────────────────────────────────────────────────┘
                                      │
          ┌───────────┬───────────────┼───────────────┬───────────┐
          ▼           ▼               ▼               ▼           ▼
       Napalm/Gel   PGBoss        vectors        voice       cloud
       (graph+       (jobs)       (local /       sidecar     rented
        policy)                   Parasail)                  planes*
```

\*Every cloud-rented plane exposes a **healthcheck**. The Dart server
aggregates them on `GET /health` (and `/api/health`). A plane that cannot
be probed is not “integrated” yet.

```mermaid
flowchart LR
  UI["UI"] <--> BLOC["BLOC"]
  BLOC --> REPO["Client repository"]
  REPO --> CLIENT["API client"]
  CLIENT --> EDGE["Dart HTTP edge"]
  EDGE --> SREPO["Server repository"]
  SREPO --> GEL["Gel + Postgres"]
  SREPO --> JOBS["PGBoss jobs"]
  SREPO --> VEC["Vectors"]
  SREPO --> CLOUD["Cloud clients\n+ healthchecks"]
```

---

## Layer rules

| Layer | Owns | Must not |
|-------|------|----------|
| **UI** | Widgets, layout, binding to bloc state/events | Call repositories, API clients, or HTTP |
| **BLOC** | Event → state; orchestration of *when* | Call API clients or HTTP; hold compound multi-call logic |
| **Client repository** | Use-cases that combine one or more API-client commands | Know Flutter widgets; talk past the API client to the network |
| **API client** | One HTTP command ↔ one server route (or stream) | Compose multi-step product flows; know UI/bloc |
| **Dart HTTP edge** | Auth, parse body, status codes, wire to server repos | Inline multi-step business flows or third-party fan-out |
| **Server repository** | Compound server use-cases across DB + other clients | Be called from Flutter; leak raw EdgeQL into the HTTP file forever |
| **Clients / DB / jobs / cloud** | Single-system I/O; each cloud plane has `health`/`ping` | Call “up” the chain |

**Direction:** dependencies point **down** the chain only.
**Talking:** a layer only addresses its **immediate** neighbor.

Bloc talks to repository. Repository talks to API client(s). API client
talks to the Dart server. The Dart server repository talks to Gel,
PGBoss, embeddings, voice, Parasail, You.com, One, etc.

---

## Client package map

| Package / path | Chain role |
|----------------|------------|
| `app/lib/**/view/` | UI |
| `app/lib/**/bloc/` (and cubits) | BLOC |
| `packages/ruliad_repository` | Client repositories |
| `packages/ruliad_api_client` | API client |
| `packages/ruliad_models` | Shared DTOs (all layers may use types) |
| `server/ruliad` | HTTP edge + server repositories + outbound clients |
| `schema/` | Gel schema, policies, named EdgeQL (DB contract) |

Feature folders under `app/lib/<feature>/` stay feature-first for UI +
bloc. Repositories live in `ruliad_repository` so evals and other
Dart callers can reuse the same compounds without Flutter.

---

## Healthchecks (required)

Every rented or optional plane must answer a cheap probe the server can
call and surface on `/health`:

| Plane | Probe (concept) | Reported on `/health` |
|-------|-----------------|------------------------|
| Chat providers (Parasail, Ollama, …) | model / ping | `agent`, `chat.*` |
| Local / cloud embeddings | ready flag / ping | `embeddings`, `cloud_embeddings` |
| PGBoss / jobs | runner present | `jobs` |
| Voice sidecar | `/api/status` | `voice` |
| Connect sidecar (One) | `/health` | (extend as wired) |
| You.com / geocoder / others | provider ping | existing keys + new ones as added |

If you add a cloud dependency, add its health probe in the same change.

---

## Alignment status

| Slice | Status |
|-------|--------|
| Docs + this chain | Done |
| `ruliad_repository` package | Done (auth, memory, jobs, chat, voice, one, health) |
| Sign-in / Memory / Jobs / Chat / Voice / App | Done (blocs → repositories) |
| Tools page | Done via `OneRepository` |
| Session cubit | N/A (local session state only; no API) |
| Server: `AuthRepository` extracted | Started |
| Server: remaining compounds out of `app.dart` | Next |
| All cloud planes on `/health` | Connect + voice + chat + embeddings + jobs reported |

New features ship on the full chain. Existing skips are debt, not a
pattern.

---

## Checklist for a change

1. UI only dispatches events / reads state.
2. Bloc only calls repository methods.
3. Multi-call or multi-client logic lives in a repository.
4. API client methods stay thin and 1:1 with routes.
5. Server compounds live in server repositories, not giant route bodies.
6. New cloud plane → healthcheck on `/health` in the same PR.
