---
title: Interview Prep — System-Design Reps
companion: INTERVIEW-PREP-iOS-Architecture.md (Part 3)
status: active
last-updated: 2026-06-09
---

# System-Design Reps — 5 Worked Answers

Five iOS system-design prompts run through the **Part 3 8-step framework**:
`1 Scope/scale → 2 Client layers → 3 Data flow → 4 Network → 5 Persistence → 6 Security → 7 Failure → 8 Trade-offs (v1 vs later)`.

Each answer ≤1 page. Speak the framework out loud, draw the Mermaid, name what you defer.

---

## Rep A — Chat / Messaging

1. **Scope** — 1:1 + group; real-time delivery; read receipts/typing; offline send queue; ordered history. Scale: assume 10k DAU, fan-out small. Ask: E2E encryption? media? message edit/delete?
2. **Layers** — `ChatView → ChatViewModel → SendMessageUseCase / ObserveThreadUseCase → MessagesRepository` (+ `RealtimeClient` transport).
3. **Data flow** — keyset pagination on `(created_at, id)` for history; live tail via WebSocket subscription per thread; optimistic insert (`status: .sending`) reconciled by server ack.
4. **Network** — WebSocket for live; REST `POST /messages` for send with **client-generated UUID = idempotency key** (dedupe double-send); JWT bearer; reconnect with backoff + resubscribe.
5. **Persistence** — SwiftData store keyed by `threadId`; outbox table for unsent messages; cache invalidation = append-only, never TTL the log.
6. **Security** — TLS + pinning; RLS scopes messages to thread members; optional E2E (libsignal-style) → server stores ciphertext only.
7. **Failure** — offline: queue in outbox, flush on reconnect; out-of-order delivery: sort by server seq, not arrival; dup ack: idempotency UUID drops it; clock skew: trust server `created_at`.
8. **Trade-offs** — **v1**: REST send + polling tail, optimistic UI, no E2E. **Later**: WebSocket realtime, E2E, media, push-on-background.

```mermaid
flowchart LR
    V[ChatView] --> VM[ChatViewModel]
    VM --> UC[Send/Observe UseCase]
    UC --> RT[RealtimeClient WS]
    UC --> REST[POST /messages + UUID]
    UC --> DB[(SwiftData outbox + log)]
    REST --> SRV[Server + RLS]
    RT -.live tail.-> SRV
```
**One-liner:** *client UUID as idempotency key + server sequence number = no dupes, correct order even on flaky networks.*

---

## Rep B — Social Feed w/ Pagination

1. **Scope** — read-heavy, infinite scroll, ranked or reverse-chron; pull-to-refresh; show stale offline; eventual consistency OK. Ask: ranking server-side? media-heavy?
2. **Layers** — `FeedView → FeedViewModel → LoadFeedUseCase → FeedRepository` (Cached decorator).
3. **Data flow** — **keyset/cursor pagination** on `(score|created_at, id)` — never `OFFSET` (drifts as feed mutates); prefetch next page at ~80% scroll; memory cache returns instantly + background refresh.
4. **Network** — `GET /feed?cursor=<opaque>&limit=25`; JWT; retry idempotent GET with backoff+jitter; ETag / `If-None-Match` for cheap refresh.
5. **Persistence** — SwiftData mirror of first N pages for cold-launch offline; image cache (downsampled, disk LRU); invalidate on pull-to-refresh, TTL the rest.
6. **Security** — RLS / visibility rules server-side; no private fields cached plaintext; signed URLs for media.
7. **Failure** — offline: show last page + "last updated" stamp; cursor gap (item deleted): server returns stable cursor, client tolerates holes; duplicate item across pages: dedupe by id on insert.
8. **Trade-offs** — **v1**: reverse-chron, memory cache + refresh, keyset paging. **Later**: server ranking, durable offline store, read-tracking, prefetch tuning.

```mermaid
flowchart LR
    V[FeedView] --> VM[FeedViewModel]
    VM --> UC[LoadFeedUseCase]
    UC --> C{Cached?}
    C -- hit --> M[(Memory cache)]
    C -- miss/refresh --> N[GET /feed?cursor]
    N --> DB[(SwiftData mirror)]
    M -.background refresh.-> N
```
**One-liner:** *keyset cursor over OFFSET — stable pages even while the feed mutates under you.*

---

## Rep C — Offline-Sync Notes

1. **Scope** — full CRUD offline-first; sync across devices; multi-device edit → conflicts. Scale: single-user data, low write rate, high correctness bar. Ask: last-write-wins OK or need merge?
2. **Layers** — `NoteView → NoteViewModel → SaveNote/SyncUseCase → NotesRepository` over a **local SwiftData store as source of truth**.
3. **Data flow** — write-local-first (instant UX); background sync engine pushes dirty rows, pulls server changes since `lastSyncToken`; each row carries `updatedAt` + `version`.
4. **Network** — `POST /sync { since, mutations[] }` → returns `{ newToken, serverChanges[] }`; idempotency via per-mutation UUID; delta sync, not full snapshot.
5. **Persistence** — SwiftData is authoritative locally; `dirty` flag + `deletedAt` tombstones (soft delete so deletes propagate); sync cursor persisted.
6. **Security** — at-rest encryption (FileProtection / encrypted store); RLS scopes notes to `auth.uid()`; TLS+pinning.
7. **Failure** — **conflict resolution**: default server-authoritative or LWW by `updatedAt`; field-level merge later; offline edits queue as mutations; partial sync: token only advances on full success (resumable).
8. **Trade-offs** — **v1**: LWW, soft-delete tombstones, delta sync token. **Later**: CRDT/field-merge, attachment sync, conflict-resolution UI.

```mermaid
flowchart LR
    V[NoteView] --> VM[NoteViewModel]
    VM --> L[(SwiftData = truth)]
    L --> SE[Sync engine]
    SE -- push dirty --> SRV[POST /sync since=token]
    SRV -- serverChanges --> SE
    SE --> L
```
**One-liner:** *local store is the source of truth; sync is a delta exchange keyed by a monotonic token + per-row version for conflict detection.*

---

## Rep D — Payments / Wallet (FinVault's home turf)

1. **Scope** — move money between accounts; balance must never go negative; exactly-once; auditable; re-auth per transaction. High correctness, low latency tolerance for double-charge = 0.
2. **Layers** — `TransferView → TransferViewModel → SubmitTransferUseCase → AccountsRepo/TransactionsRepo` + `BiometricAuthenticator` + `AppAttestService`.
3. **Data flow** — client validates against fresh balances (UX only); server RPC is authoritative; receipt returned + ledger appended; transactions feed refreshes.
4. **Network** — `POST /transfer + JWT + Idempotency-Key`; **retry only with same key** (safe replay); no client-side debit-then-credit.
5. **Persistence** — server: one Postgres transaction = balance check + debit + credit + 2 ledger rows + audit + idempotency row, all-or-nothing; client caches balances (invalidate on transfer success).
6. **Security** — biometrics re-auth for *this* action; App Attest verified on-device **and** re-verified server-side; RLS on rows; TLS+pinning; PAN/balance never plaintext-cached.
7. **Failure** — flaky network/double-tap: idempotency key replays same receipt (no double charge); insufficient funds: server rejects under RLS even if client tampered; crash mid-transfer: transaction rolls back, no half-transfer.
8. **Trade-offs** — **v1**: synchronous server-mediated RPC, idempotency, audit-in-transaction. **Later**: async settlement queue, multi-currency FX, scheduled/recurring transfers.

```mermaid
sequenceDiagram
    participant UC as SubmitTransferUseCase
    participant BIO as Biometrics
    participant EF as Edge Fn /transfer
    participant RPC as execute_transfer
    UC->>BIO: re-auth this action
    UC->>EF: POST + JWT + Idempotency-Key
    EF->>EF: verify AppAttest + JWT + shape
    EF->>RPC: one atomic txn
    RPC-->>EF: receipt / error
    EF-->>UC: 200 / 4xx
```
**One-liner:** *the client never does two writes — atomicity + idempotency live in one server RPC the moment money moves.*

---

## Rep E — Large File Upload + Resume

1. **Scope** — upload large media (video/docs) reliably over flaky mobile; resume after kill/background; show progress; dedupe. Ask: max size? background upload required?
2. **Layers** — `UploadView → UploadViewModel → UploadFileUseCase → UploadRepository` over `URLSession` background config.
3. **Data flow** — **chunked / multipart upload**: split into parts, upload each, server reassembles; track uploaded offset; resume from last confirmed part.
4. **Network** — init `POST /uploads → uploadId`; `PUT /uploads/{id}/parts/{n}` (idempotent per part — re-PUT safe); `POST /uploads/{id}/complete`; `URLSession` **background session** so OS continues after suspend.
5. **Persistence** — local manifest (uploadId, file hash, parts done) in SwiftData; survives app kill → resume; content-addressed by hash for dedupe.
6. **Security** — pre-signed upload URLs (short-lived); TLS+pinning; server validates size/MIME/owner; virus-scan async.
7. **Failure** — network drop: retry that part w/ backoff; app killed: background session finishes or manifest resumes; duplicate file: hash match → skip; partial server state: `complete` only succeeds if all parts present (atomic finalize).
8. **Trade-offs** — **v1**: chunked PUT + background session + local manifest resume. **Later**: parallel part uploads, adaptive chunk size by bandwidth, client-side compression/transcode.

```mermaid
flowchart LR
    V[UploadView] --> VM[UploadViewModel]
    VM --> UC[UploadFileUseCase]
    UC --> M[(Manifest: id, hash, parts)]
    UC --> S[URLSession background]
    S --> P1[PUT part n]
    P1 --> CMP[POST complete]
    CMP --> SRV[Server reassemble]
```
**One-liner:** *chunked PUT + persisted manifest + URLSession background config = resume across network drops AND app kills.*

---

## Cross-cutting reflexes (say these regardless of prompt)
- **Idempotency key on every mutation** — flaky mobile = guaranteed retries.
- **Keyset over OFFSET** — stable pagination under mutation.
- **Server is source of truth; client validation is UX.**
- **Name what you defer for v1 and why** — that's the senior signal.
- **Offline = local store as truth + delta sync, not "cache the responses".**
