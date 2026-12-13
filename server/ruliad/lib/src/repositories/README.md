# Server repositories

Part of the normative chain
(`docs/architecture-chain.md`):

```text
HTTP edge → Server repository → Gel / jobs / vectors / third-party clients
```

Route handlers in `app.dart` should stay thin: parse, auth, call a
repository, map the result to a status code.

Compound flows (sign-in + session issue, chat turn + tools + memory write,
One extract + graph upsert, health aggregation across planes) belong in
classes here — not inline in the giant router.

Each outbound / rented plane must expose a cheap probe that
`GET /health` can include.

**Status:** `auth_repository.dart` owns sign-in. Keep extracting chat,
One, voice, and job compounds from `app.dart`. New endpoints should land
as repository methods from day one.
