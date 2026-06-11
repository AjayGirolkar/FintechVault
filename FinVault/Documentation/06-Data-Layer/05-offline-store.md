# Durable Offline Store for Transactions (SwiftData)

Status: opt-in (off by default). Enable with `FINVAULT_OFFLINE=1` (env) or the
`-offlineStore` launch argument. When disabled, the transactions repository behaves
exactly as before — this feature adds a transparent decorator and nothing else.

## Why

The existing `CachedTransactionsRepository` uses a JSON blob cache (`CacheStore`) that
only serves as an offline fallback keyed by `(accountID, limit)`. This feature adds a
**row-level, durable SwiftData store** so transactions survive relaunch, support
per-row server-authoritative conflict resolution, and expose a real TTL via a
per-row `fetchedAt` timestamp.

It slots in behind the **unchanged** `TransactionsRepositorying` protocol:

```swift
protocol TransactionsRepositorying: Sendable {
    func transactions(for accountID: UUID, limit: Int) async throws -> [Transaction]
    func append(_ transaction: Transaction) async throws
}
```

## Components

| Type | Layer | Role |
|------|-------|------|
| `TransactionEntity` (`@Model`) | Data/Persistence | SwiftData row: `id, accountID, date, merchant, memo, currencyCode, minorUnits, direction, fetchedAt` |
| `SwiftDataTransactionsStore` (`actor`) | Data/Persistence | Owns `ModelContainer` + background `ModelContext`; maps entity ↔ `Transaction` at the actor boundary |
| `OfflineTransactionsRepository` (`struct`) | Data/Persistence | Decorator over a remote `TransactionsRepositorying` + the store |

`Money` is persisted as `currencyCode: String` + `minorUnits: Int` (integer paise) and
reconstructed as `Money(amount: Decimal(minorUnits) / 100, currencyCode:)`. Minor-unit
conversion uses half-up rounding at scale 0 to avoid binary-float drift.

## Read / Write / Sync paths

```mermaid
flowchart TD
    VM[ViewModel / UseCase] -->|transactions for: limit:| Repo[OfflineTransactionsRepository]

    subgraph Read
        Repo -->|1 read| Store[(SwiftDataTransactionsStore)]
        Store -->|cached rows + newestFetchedAt| Repo
        Repo -->|2 TTL check| Fresh{fetchedAt within maxAge?}
        Fresh -->|yes, non-empty| ServeCache[Return cached rows]
        Fresh -->|no / empty| Remote[Remote repo]
        Remote -->|3a success| WriteThrough[Upsert by id, stamp fetchedAt]
        WriteThrough --> Store
        WriteThrough --> ServeRemote[Return remote rows]
        Remote -->|3b failure| Fallback{cached rows exist?}
        Fallback -->|yes| ServeStale[Return last-known rows]
        Fallback -->|no| Rethrow[Throw remote error]
    end

    subgraph Write
        Repo -->|append| LocalFirst[Upsert row locally, fetchedAt = now]
        LocalFirst --> Store
        LocalFirst --> Forward[remote.append]
        Forward --> Remote
    end
```

## Invalidation / TTL

- Freshness is per-account, derived from `max(fetchedAt)` across that account's rows.
- `maxAge` (default **300s**) gates revalidation. Within TTL and with at least one
  cached row, reads are served from the store with **no network call**.
- Past TTL, on empty cache, or when freshness is unknown, the decorator revalidates
  from the remote and writes through.
- There is no explicit cache-clear: rows are overwritten in place on each successful
  revalidation, keeping the store self-healing.

## Conflict resolution — server wins

On every successful remote read the decorator performs an **upsert keyed by `id`**:
a remote row with the same `id` as a local row overwrites all its fields and refreshes
`fetchedAt`. The server is authoritative; locally-stamped rows from `append` are
provisional and get reconciled on the next revalidation. No duplicate rows are created
for a conflicting `id`.

## Concurrency / Sendable boundary

- `ModelContext` is **not `Sendable`**. It is created and used **only inside**
  `SwiftDataTransactionsStore` and never crosses an actor boundary.
- Callers exchange only the `Sendable` `Transaction` value type. Mapping
  `TransactionEntity` ↔ `Transaction` happens on the actor, so no `@Model` instance
  ever escapes the actor.
- `OfflineTransactionsRepository` is a `Sendable` `struct`; its `now` clock is a
  `@Sendable () -> Date` closure (injectable for deterministic TTL tests).
- Store bootstrap mirrors `CacheStore`: `fatalError` only on non-recoverable
  schema/container failure.

## v1 vs later

**v1 (this change)**
- Cache-first read, TTL revalidation, write-through, offline-read fallback.
- Server-authoritative upsert-by-id.
- Local-first `append` (persist, then forward to remote).

**Later**
- **Delta sync**: fetch only rows changed since a server cursor / `updatedAt`
  watermark instead of re-reading the page; prune rows the server has deleted.
- **Outbox for offline writes**: queue `append`s that fail remotely and replay them
  with retry/backoff + idempotency keys, surfacing a "pending sync" state.
- **Retention / eviction**: cap rows per account and evict oldest beyond the window.
- **Field-level encryption at rest** for merchant/memo via `CryptoService`, matching
  the `SecureStoreActor` pattern (amounts already stored as opaque minor-unit ints).
- **Cross-field freshness** (per-row TTL vs per-account) if pages start mixing ages.
