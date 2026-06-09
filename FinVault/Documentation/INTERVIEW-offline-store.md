---
title: "Offline Store Design — Durable SwiftData layer (Session 4)"
companion: INTERVIEW-PREP-iOS-Architecture.md
status: active
last-updated: 2026-06-09
---

# Offline Store Design — SwiftData

Whiteboard-ready design + compilable sketch for the durable offline layer.
Deliverable for Session 4 of the interview roadmap.

---

## 0. The honest current state (correct the premise)

The roadmap says "currently memory cache only." Not quite — say this in the interview, it shows you read the code:

`CacheStore` (in `iOSKit/CacheKit`) is **already SwiftData-backed**, but it is an **opaque blob key-value store**:

```swift
@Model final class CacheEntry {
    @Attribute(.unique) var key: String   // e.g. "transactions_<uuid>_50"
    var payload: Data                      // JSON blob of [Transaction]
    var cachedAt: Date                     // stored… but never read
}
```

`CachedTransactionsRepository` then does read-through:

```swift
func transactions(for accountID: UUID, limit: Int) async throws -> [Transaction] {
    let key = CacheKey.transactions(accountID: accountID, limit: limit)
    do {
        let result = try await live.transactions(for: accountID, limit: limit)
        try? await cache.save(result, forKey: key)   // write-through on success
        return result
    } catch where error.isNetworkOffline {
        if let cached: [Transaction] = try? await cache.load([Transaction].self, forKey: key) {
            return cached                              // serve stale on offline
        }
        throw error
    }
}
```

**What that design buys / costs:**

| Capability | Blob KV (today) | Typed row store (this design) |
|---|---|---|
| Durable across launches | ✅ (SwiftData on disk) | ✅ |
| Serve last response offline | ✅ | ✅ |
| Query / filter / sort locally | ❌ (whole blob in/out) | ✅ (`FetchDescriptor` + `#Predicate`) |
| Cache `limit:20` reused for `limit:50` | ❌ (each key its own blob → duplicated rows) | ✅ (one row set, slice by limit) |
| TTL actually enforced | ❌ (`cachedAt` written, never checked) | ✅ |
| Partial / incremental merge | ❌ (full overwrite) | ✅ (upsert by id) |
| Per-row invalidation | ❌ (clears 3 hard-coded limits: 20/50/100) | ✅ (tombstone by id) |
| Optimistic offline write + reconcile | ❌ | ✅ (sync state machine) |

So the gap is **not durability — it's granularity**. We're upgrading from "cache the HTTP response" to "own a local replica of the rows."

**Goals:** queryable local replica, enforced TTL, id-level upsert/tombstone, server-authoritative conflict resolution, reconnect sync, same `TransactionsRepositorying` protocol (drop-in, zero call-site change).

**Non-goals:** general bidirectional sync engine, CRDTs, multi-device merge. FinVault's ledger is **server-authored** (Edge Functions own atomic debit+credit — see `LiveTransactionsRepository.append` no-op), so the offline write story is deliberately thin. I call that out explicitly below rather than over-engineer.

---

## 1. Schema

Mirror the **wire/DB shape**, not the domain struct — store `amountMinor: Int` + `currency`, not `Money`/`Decimal`. Reasons: avoids SwiftData persisting a nested Codable value type, matches PostgREST `amount_minor`, and map-at-the-boundary is the cleaner answer. Map to the `Transaction` domain type on read.

```swift
import Foundation
import SwiftData

@Model
final class StoredTransaction {
    @Attribute(.unique) var id: UUID        // server primary key — upsert anchor
    var accountID: UUID
    var date: Date                          // domain `date` ← DB `ts`
    var merchant: String
    var memo: String?
    var amountMinor: Int                    // Money.amount * 100, integer to avoid FP drift
    var currency: String
    var direction: String                   // Transaction.Direction.rawValue

    // ---- sync metadata (not part of the domain entity) ----
    var serverUpdatedAt: Date?              // server version clock for last-writer-wins
    var localUpdatedAt: Date                // last local mutation
    var syncState: String                   // SyncState.rawValue
    var isTombstoned: Bool                  // soft delete (server deleted_at, or pending-delete)

    init(id: UUID, accountID: UUID, date: Date, merchant: String, memo: String?,
         amountMinor: Int, currency: String, direction: String,
         serverUpdatedAt: Date?, syncState: SyncState = .synced) {
        self.id = id; self.accountID = accountID; self.date = date
        self.merchant = merchant; self.memo = memo
        self.amountMinor = amountMinor; self.currency = currency; self.direction = direction
        self.serverUpdatedAt = serverUpdatedAt
        self.localUpdatedAt = .now
        self.syncState = syncState.rawValue
        self.isTombstoned = false
    }
}

enum SyncState: String, Codable, Sendable {
    case synced          // matches server
    case pendingCreate   // inserted locally, not yet on server (optimistic)
    case pendingDelete   // marked for delete, server not yet told
}

/// Per-account freshness, so TTL is scoped (not one global timestamp).
@Model
final class AccountSyncMeta {
    @Attribute(.unique) var accountID: UUID
    var lastSyncedAt: Date
    init(accountID: UUID, lastSyncedAt: Date = .now) {
        self.accountID = accountID; self.lastSyncedAt = lastSyncedAt
    }
}
```

**Mapping helpers** (boundary, keep them tiny):

```swift
extension StoredTransaction {
    func toDomain() -> Transaction? {
        guard let dir = Transaction.Direction(rawValue: direction) else { return nil }
        return Transaction(
            id: id, accountID: accountID, date: date, merchant: merchant, memo: memo,
            amount: Money(amount: Decimal(amountMinor) / 100, currencyCode: currency),
            direction: dir
        )
    }
}
```

---

## 2. The store — behind the same protocol

Same `TransactionsRepositorying`. The view models never know it changed. Actor for the same isolation guarantee `CacheStore` already gives.

```swift
import Foundation
import SwiftData

actor SwiftDataTransactionsStore: TransactionsRepositorying {
    private let live: any TransactionsRepositorying
    private let context: ModelContext
    private let ttl: TimeInterval

    init(live: any TransactionsRepositorying, container: ModelContainer, ttl: TimeInterval = 300) {
        self.live = live
        self.context = ModelContext(container)
        self.context.autosaveEnabled = false   // match CacheStore: explicit saves
        self.ttl = ttl
    }

    // MARK: Read — read-through with TTL + offline fallback
    func transactions(for accountID: UUID, limit: Int) async throws -> [Transaction] {
        if isFresh(accountID) {                       // within TTL → serve local, skip network
            return try localTransactions(accountID, limit: limit)
        }
        do {
            let fresh = try await live.transactions(for: accountID, limit: limit)
            try reconcile(server: fresh, accountID: accountID)   // upsert + tombstone
            try markSynced(accountID)
            return try localTransactions(accountID, limit: limit)  // single source of truth = store
        } catch where error.isNetworkOffline {
            return try localTransactions(accountID, limit: limit)  // serve stale, never throw offline
        }
    }

    // MARK: Write — see §5; FinVault ledger is server-authored
    func append(_ transaction: Transaction) async throws {
        try await live.append(transaction)            // no-op on live (Edge Fn owns ledger)
        // Optimistic local row so offline UI reflects intent; reconciled on next sync.
        try upsertLocal(transaction, state: .pendingCreate)
    }
}
```

### Local query (replaces "load the whole blob")

```swift
private func localTransactions(_ accountID: UUID, limit: Int) throws -> [Transaction] {
    var d = FetchDescriptor<StoredTransaction>(
        predicate: #Predicate { $0.accountID == accountID && !$0.isTombstoned },
        sortBy: [SortDescriptor(\.date, order: .reverse)]   // newest-first, matches live
    )
    d.fetchLimit = limit
    return try context.fetch(d).compactMap { $0.toDomain() }
}
```

This is the payoff: `limit:20` and `limit:50` read **the same rows**, just a different `fetchLimit`. The blob store cached them as two separate, duplicated payloads.

---

## 3. Read path

```mermaid
flowchart TD
    A[VM calls transactions(account, limit)] --> B{Local fresh?\nlastSyncedAt within TTL}
    B -- yes --> L[Fetch local rows\npredicate + fetchLimit]
    B -- no --> N[Call live.transactions]
    N -- success --> R[reconcile: upsert by id\n+ tombstone missing]
    R --> M[mark account synced]
    M --> L
    N -- offline error --> L
    N -- other error --> E[throw]
    L --> RET[map StoredTransaction → Transaction]
```

Rules:
- **Fresh window** → no network at all (saves battery + tokens). Offline-first: local is the default source, network is the refresher.
- **Stale + online** → refetch, reconcile, then read **from the store** (not the live array) so the store is the single source of truth and any tombstone/merge is reflected.
- **Stale + offline** → serve whatever's local; never surface the offline error to the UI.

---

## 4. TTL / invalidation

```swift
private func isFresh(_ accountID: UUID) -> Bool {
    guard let meta = try? context.fetch(
        FetchDescriptor<AccountSyncMeta>(predicate: #Predicate { $0.accountID == accountID })
    ).first else { return false }
    return Date.now.timeIntervalSince(meta.lastSyncedAt) < ttl
}

private func markSynced(_ accountID: UUID) throws {
    if let meta = try context.fetch(
        FetchDescriptor<AccountSyncMeta>(predicate: #Predicate { $0.accountID == accountID })
    ).first {
        meta.lastSyncedAt = .now
    } else {
        context.insert(AccountSyncMeta(accountID: accountID))
    }
    try context.save()
}
```

- **Per-account TTL**, not global — one stale account shouldn't force refetch of all.
- TTL is **time-based passive invalidation**. Event-based invalidation (after a transfer) is explicit: `SubmitTransferUseCase` calls `append`, which we make set the account stale (`lastSyncedAt = .distantPast`) so the next read forces a server refetch of the authoritative ledger. That replaces the old approach of clearing 3 hard-coded limit keys (20/50/100) — which silently missed any other limit.

---

## 5. Write path (and FinVault's honest caveat)

FinVault's ledger is **server-authored**: `transfer`/`pay-bill` Edge Functions emit atomic debit+credit; `LiveTransactionsRepository.append` is a deliberate no-op (a client insert would double-write the debit). So there is **no true offline create** for transactions — you cannot mint a ledger entry on-device.

What the store still does:
1. **Optimistic local row** (`syncState = .pendingCreate`) so an offline-initiated transfer shows immediately in the list.
2. On reconnect, the authoritative refetch **reconciles**: the server's real row (same id, or a server-generated id) wins; the optimistic row is replaced or tombstoned.

```swift
private func upsertLocal(_ t: Transaction, state: SyncState) throws {
    let id = t.id
    if let row = try context.fetch(
        FetchDescriptor<StoredTransaction>(predicate: #Predicate { $0.id == id })
    ).first {
        row.merchant = t.merchant; row.memo = t.memo
        row.amountMinor = NSDecimalNumber(decimal: t.amount.amount * 100).intValue
        row.direction = t.direction.rawValue
        row.localUpdatedAt = .now; row.syncState = state.rawValue
    } else {
        context.insert(StoredTransaction(
            id: id, accountID: t.accountID, date: t.date, merchant: t.merchant, memo: t.memo,
            amountMinor: NSDecimalNumber(decimal: t.amount.amount * 100).intValue,
            currency: t.amount.currencyCode, direction: t.direction.rawValue,
            serverUpdatedAt: nil, syncState: state
        ))
    }
    try context.save()
}
```

```mermaid
flowchart TD
    A[append(txn) offline] --> B[live.append → no-op]
    B --> C[upsertLocal state=pendingCreate]
    C --> D[mark account stale]
    D --> E[UI shows optimistic row]
    E -. reconnect .-> F[next read → live refetch]
    F --> G[reconcile: server row wins\npendingCreate replaced/tombstoned]
```

> Interview framing: "For an entity the client *can* author offline (e.g. a draft note), this same `pendingCreate` row would feed an **outbox**: on reconnect I flush pending rows to the server, then reconcile. FinVault's ledger is server-authored, so I keep the outbox shape but the flush is a no-op — I don't fake offline money movement."

---

## 6. Conflict resolution — server-authoritative (LWW)

Policy: **the server always wins.** `serverUpdatedAt` is the version clock. Last-writer-wins where "last writer" is defined as the server. Local `pendingCreate` is only ever a placeholder, never authoritative.

```swift
private func reconcile(server rows: [Transaction], accountID: UUID) throws {
    let serverIDs = Set(rows.map(\.id))

    // 1. Upsert every server row — server fields overwrite local, clears pending state.
    for t in rows { try upsertLocal(t, state: .synced) }

    // 2. Tombstone local rows the server no longer returns — BUT only within the
    //    fetched window. With limit-based paging, "missing" ≠ "deleted" for older rows.
    let fetched = rows.map(\.date)
    guard let oldestFetched = fetched.min() else { return }
    let stale = try context.fetch(FetchDescriptor<StoredTransaction>(
        predicate: #Predicate {
            $0.accountID == accountID && $0.date >= oldestFetched && !$0.isTombstoned
        }
    ))
    for row in stale where !serverIDs.contains(row.id) {
        row.isTombstoned = true          // server soft-deleted it (deleted_at) → tombstone locally
        row.syncState = SyncState.synced.rawValue
    }
    try context.save()
}
```

**The subtle bug I'm avoiding (senior signal):** naively "tombstone every local row whose id isn't in the server response" deletes the entire history beyond page 1, because a `limit:20` fetch legitimately omits rows 21+. I bound tombstoning to `date >= oldestFetched` — the window the fetch actually covered. Anything older is untouched. A true reconciliation of deletes needs either a **full sync** or a **keyset cursor** (see §8).

---

## 7. Sync-on-reconnect

Triggered by `NWPathMonitor` going `.satisfied`. Two phases: flush outbox, then refresh stale accounts.

```swift
func syncOnReconnect() async {
    // 1. Flush pending writes (no-op for ledger; real for client-authored entities).
    let pending = (try? context.fetch(FetchDescriptor<StoredTransaction>(
        predicate: #Predicate { $0.syncState == "pendingCreate" }
    ))) ?? []
    for row in pending {
        guard let txn = row.toDomain() else { continue }
        try? await live.append(txn)            // ledger: no-op; just clears optimistic intent
    }
    // 2. Force-refresh every account we have meta for (drop TTL guard).
    let metas = (try? context.fetch(FetchDescriptor<AccountSyncMeta>())) ?? []
    for meta in metas {
        if let fresh = try? await live.transactions(for: meta.accountID, limit: 50) {
            try? reconcile(server: fresh, accountID: meta.accountID)
            try? markSynced(meta.accountID)
        }
    }
}
```

```mermaid
flowchart LR
    NW[NWPathMonitor → .satisfied] --> S[syncOnReconnect]
    S --> P[flush pendingCreate rows]
    P --> R[refetch each known account]
    R --> RC[reconcile upsert + bounded tombstone]
    RC --> MS[markSynced]
```

---

## 8. v1 vs later

| | v1 (this sketch) | Later |
|---|---|---|
| Paging | `fetchLimit` over local rows | **Keyset cursor** (`ts < lastSeen`) so reconcile knows the exact window → safe full delete-detection |
| Delete detection | bounded to fetched date window | server `deleted_at >= since` delta feed, or tombstone table |
| Freshness | per-account TTL (300s) | server `updated_since` delta sync (pull only changed rows) |
| Conflict | server-authoritative LWW | per-field merge only if client ever authors (not needed for ledger) |
| Trigger | NWPathMonitor + read-time TTL | + background refresh (`BGAppRefreshTask`) |
| Migration | new `ModelContainer`, additive | `SchemaMigrationPlan` / `VersionedSchema` for any field change |

---

## 9. Gotchas (the "one thing that bites you" per topic)

1. **`ModelContext` is not `Sendable`.** Own it inside the `actor`; never pass it across isolation. The actor *is* the serialization boundary — same pattern `CacheStore` already uses.
2. **`autosaveEnabled = false` + explicit `save()`.** Default autosave can interleave with your reconcile mid-batch and persist a half-merged state. Batch the upserts, save once.
3. **`#Predicate` can't call your own funcs / use enums directly.** It compiles to a query — capture a plain `let id = t.id` and compare primitives (`syncState == "pendingCreate"`, not `== .pendingCreate`). That's why `syncState` is a `String`, not the enum.
4. **Decimal → Int.** `NSDecimalNumber(decimal:).intValue`, store minor units. Never persist `Double` money; never let SwiftData store `Decimal` you'll later compare for equality.
5. **Tombstone window bug** (§6) — the headline trap. "Missing from a paged response" ≠ "deleted."
6. **`@Attribute(.unique)` on `id` is what makes upsert work** — but SwiftData "unique" upsert-on-insert can silently replace; I fetch-then-mutate explicitly so I control the merge and the `syncState`.
7. **TTL clock is device time** — user changing the clock or DST can make `lastSyncedAt` look fresh/stale wrongly. Acceptable for a cache; if it mattered, use server `updated_at` as the freshness anchor.

---

## 10. 60-second verbal answer (rehearse this)

> "FinVault already persists to SwiftData, but as opaque JSON blobs keyed by the request — durable, but you can't query, merge, or TTL it, and `limit:20` and `limit:50` cache as duplicate payloads. I'd replace the blob with a typed `StoredTransaction` `@Model` keyed on the server id, plus sync metadata: a server version clock, a sync state, a soft-delete tombstone, and a per-account freshness timestamp. The repo keeps the exact same `TransactionsRepositorying` protocol — read-through: if the account's within TTL I serve local and skip the network; otherwise I fetch, reconcile by upserting server rows and tombstoning ones the server dropped *within the fetched window*, then read back from the store as the single source of truth. Offline, I serve stale and never throw. Conflict resolution is server-authoritative last-writer-wins — and I lean on the fact that FinVault's ledger is server-authored, so I don't fake offline writes; I keep an outbox shape but the flush is a no-op for money. The one trap I call out is delete-detection across paged fetches — naive tombstoning nukes page 2+, so I bound it to the fetched date range and note keyset paging as the real fix."

