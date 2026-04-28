---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# SecureStoreActor

> **TL;DR** — `SecureStoreActor` is the persistence-side isolation domain for FinVault's demo data. It is a Swift `actor` holding mutable account, transaction, balance-history, and audit-log state, plus a `CryptoServicing` reference for sealing data. Three Mock repositories (Accounts, Transactions, AuditLog) delegate to it so cross-repo invariants (debit + audit append + transaction insert) hold under concurrent access. Two production gaps stand out: data is in-memory only — nothing is actually written to disk — and `reEncryptAll()` is effectively a no-op (it round-trips audit details through `seal/open` without storing the new ciphertext or rotating any persisted record).

## Concept

A Swift `actor` is a reference type with **automatic mutual exclusion** over its stored properties. Inside the actor, code runs synchronously; outside, every method call becomes `await` and the runtime serializes them. See [03-Concurrency/02-mainactor-actors.md](../03-Concurrency/02-mainactor-actors.md) for the language mechanics.

`SecureStoreActor` is the persistence-side counterpart to `@MainActor` (which owns UI). The two actor domains never share mutable state. Anything crossing the boundary must be `Sendable`.

## Why it matters

- **Cross-repo invariants.** A transfer mutates account balances *and* appends an audit log *and* inserts a transaction. If those touched three different actors, atomicity would require coordination. Putting them on one actor makes the invariant trivial.
- **Compiler-enforced thread safety.** Calling `store.applyTransfer(...)` from one task and `store.allAccounts()` from another cannot interleave the way two locked-mutex calls might subtly do. The actor serializes both.
- **Testability.** A use case test can inject a stub repository without spinning up the actor. Or it can spin one up cheaply — actors are not threads.
- **Substitutability for a real persistence layer.** When a SwiftData / Keychain-backed store ships, the actor's surface is the contract: `seedIfNeeded`, `allAccounts`, `applyTransfer`, `appendAudit`. The new impl can preserve that surface and the call sites do not change.

## In FinVault

### Anatomy

```swift
actor SecureStoreActor {
    private let crypto: any CryptoServicing

    private var accounts: [Account] = []
    private var transactions: [UUID: [Transaction]] = [:]
    private var balanceHistory: [UUID: [BalancePoint]] = [:]
    private var auditLog: [AuditEvent] = []
    private var isSeeded = false

    init(crypto: any CryptoServicing) {
        self.crypto = crypto
    }

    // …
}
```

(See [SecureStoreActor.swift](../../FinVault/FinVault/Data/Persistence/SecureStoreActor.swift).)

Five mutable slots, all private:

| Field | Holds |
|---|---|
| `accounts` | array of `Account` (the live balance table) |
| `transactions` | per-account transaction list, newest-first |
| `balanceHistory` | per-account 30-day balance time-series |
| `auditLog` | newest-first event list, capped at 200 |
| `isSeeded` | one-shot flag for `seedIfNeeded` idempotency |

Plus one immutable slot — `crypto`, used by `reEncryptAll()` only.

### Idempotent seeding

```swift
func seedIfNeeded(_ seed: @Sendable () -> SecureStoreSeed) {
    guard !isSeeded else { return }
    let payload = seed()
    accounts = payload.accounts
    transactions = payload.transactions
    balanceHistory = payload.balanceHistory
    isSeeded = true
}
```

(See [SecureStoreActor.swift:16-23](../../FinVault/FinVault/Data/Persistence/SecureStoreActor.swift#L16-L23).) Three points:

1. **`@Sendable` closure.** The seed builder runs on whatever thread the call happened on, then its return value crosses into actor isolation. Marking it `@Sendable` prevents accidental capture of non-`Sendable` state.
2. **One-shot.** Multiple Mock repos call `await store.seedIfNeeded { DemoSeed.make() }` on every method entry — the second call onward is a `guard` and a no-op.
3. **Closure form, not pre-built value.** The repo doesn't construct `DemoSeed.make()` eagerly; it lets the actor decide whether to evaluate. Cheaper when seed has already happened.

### The atomic transfer

```swift
func applyTransfer(from source: UUID, to destination: UUID, amount: Money) throws {
    guard let sourceIdx = accounts.firstIndex(where: { $0.id == source }) else {
        throw VaultError.validation(.unknown)
    }
    guard let destIdx = accounts.firstIndex(where: { $0.id == destination }) else {
        throw VaultError.validation(.unknown)
    }
    guard accounts[sourceIdx].balance.amount >= amount.amount else {
        throw VaultError.validation(.amountExceedsBalance)
    }
    accounts[sourceIdx] = accounts[sourceIdx].with(balance: accounts[sourceIdx].balance - amount)
    accounts[destIdx]   = accounts[destIdx].with(balance: accounts[destIdx].balance + amount)
}
```

(See [SecureStoreActor.swift:52-64](../../FinVault/FinVault/Data/Persistence/SecureStoreActor.swift#L52-L64).) Inside the actor everything is synchronous — no `async`, no `await`. The function is `throws` only. From outside the actor, callers see `try await store.applyTransfer(...)`. The serialization comes from the `await`.

The fact that the body is sync means **no inner-await can sneak in re-entrancy**. Re-entrancy is the actor pitfall: if a method does `await` something else, the actor briefly opens up and another method can run between resumption points. `applyTransfer` has no inner `await`, so there is no window.

### `with(balance:)` — value-type mutation idiom

```swift
private extension Account {
    func with(balance: Money) -> Account {
        Account(
            id: id, kind: kind,
            displayName: displayName,
            accountNumberSuffix: accountNumberSuffix,
            balance: balance
        )
    }
}
```

(See [SecureStoreActor.swift:93-103](../../FinVault/FinVault/Data/Persistence/SecureStoreActor.swift#L93-L103).) `Account` is `let`-only. To "update", construct a new `Account` from the old one with one field changed. The pattern scales cleanly to many fields by adding one `with(...)` per field, or moving to a single `with(transform: (inout Account) -> Void)`.

### Net worth derivation

```swift
func netWorthHistory() -> [BalancePoint] {
    guard let first = balanceHistory.values.first else { return [] }
    let dates = first.map(\.date)
    let currency = accounts.first?.balance.currencyCode ?? "USD"
    return dates.enumerated().map { index, date in
        let total = balanceHistory.values.reduce(Decimal(0)) { partial, series in
            guard index < series.count else { return partial }
            return partial + series[index].balance.amount
        }
        return BalancePoint(date: date, balance: Money(amount: total, currencyCode: currency))
    }
}
```

(See [SecureStoreActor.swift:31-42](../../FinVault/FinVault/Data/Persistence/SecureStoreActor.swift#L31-L42).) The function reads `balanceHistory` and `accounts` together to emit a synthetic per-day net-worth series. Two assumptions baked in:

- All balance series are aligned on the same date axis (taken from `first`).
- Currency comes from `accounts.first` — a placeholder for "the user's home currency". Brittle: a multi-currency portfolio would have to reconcile here, or push currency into the entity-time-series.

### Audit log with eviction

```swift
func appendAudit(_ event: AuditEvent) {
    auditLog.insert(event, at: 0)
    if auditLog.count > 200 {
        auditLog.removeLast(auditLog.count - 200)
    }
}
```

(See [SecureStoreActor.swift:66-71](../../FinVault/FinVault/Data/Persistence/SecureStoreActor.swift#L66-L71).) Newest-first via `insert(at: 0)`. Cap at 200 by trimming the tail. Trade-off: `insert(at: 0)` is O(n) — fine at 200, bad at 200,000. A real persistence impl will use an append-only structure with a window query.

### `reEncryptAll()` — currently a no-op

```swift
func reEncryptAll() throws {
    for event in auditLog {
        if let data = event.detail?.data(using: .utf8) {
            let sealed = try crypto.seal(data)
            _ = try crypto.open(sealed)
        }
    }
}
```

(See [SecureStoreActor.swift:77-84](../../FinVault/FinVault/Data/Persistence/SecureStoreActor.swift#L77-L84).) Three problems:

1. The actor never holds ciphertext — events are stored as plaintext `String?` in `event.detail`. There is nothing on disk to re-encrypt.
2. The function seals and immediately opens (round-trip), discarding the result. No state is updated.
3. The ostensible "key rotation" path therefore changes nothing. `RotateKeyUseCase` calls `cryptoService.rotateKey()` (which presumably mints a new key), then audit-logs `keyRotated` — but no existing record gets re-keyed.

Tracked as ROADMAP P0/P1: full key-rotation requires (a) sealed-at-rest storage, (b) iteration over real ciphertext, (c) re-seal with the new key, (d) atomic swap. None of that exists today.

This was already noted in [03-Concurrency/02-mainactor-actors.md](../03-Concurrency/02-mainactor-actors.md). The full-spec fix lives in Session 5 (Security).

### Memory-only persistence

Everything in this actor lives in RAM. Killing the app drops:

- All transfers ever made.
- All audit events.
- All in-place edits (beneficiary add, SIP pause, goal upsert — these go through other Mocks but follow the same in-memory pattern).

This is appropriate for a demo build. It is *not* appropriate for any user-data scenario (account deletion, lockout-after-N-attempts, sensitive-action audit retention). A real app needs:

- Encrypted SQLite/SwiftData store with the audit log persisted across launches.
- Keychain-backed encryption key with `kSecAttrAccessControl` requiring biometric to unlock.
- A migration path on key rotation that actually rewrites ciphertext.

ROADMAP P0/P1 territory; tracked Session 5.

### Public surface (what the Mocks call)

Read-side:

- `allAccounts() -> [Account]`
- `balanceHistory(for: UUID) -> [BalancePoint]`
- `netWorthHistory() -> [BalancePoint]`
- `transactions(for: UUID) -> [Transaction]`
- `recentAudit(limit: Int) -> [AuditEvent]`

Write-side:

- `seedIfNeeded(@Sendable () -> SecureStoreSeed)`
- `appendTransaction(_: Transaction)`
- `applyTransfer(from: UUID, to: UUID, amount: Money) throws`
- `appendAudit(_: AuditEvent)`
- `reEncryptAll() throws` (no-op today)

Total surface: 10 methods. Small, intentional. A real persistence impl can preserve this exact shape.

### `SecureStoreSeed` — `Sendable` payload type

```swift
struct SecureStoreSeed: Sendable {
    let accounts: [Account]
    let transactions: [UUID: [Transaction]]
    let balanceHistory: [UUID: [BalancePoint]]
}
```

A struct of `Sendable` collections of `Sendable` entities. Crosses the actor boundary safely. Note the audit log is *not* in the seed — fresh actors start with an empty audit log so seeding a UI test does not pre-pollute it.

## Best practices observed

- **Single actor for cross-cutting invariants.** Account balance + transaction + audit log all live in one isolation domain.
- **`@Sendable () -> SecureStoreSeed` closure** for seeding — defers evaluation, keeps the boundary clean.
- **Sync method bodies** inside the actor — no inner `await`, no re-entrancy holes.
- **Eviction policy at the persistence boundary** — audit-log trim at 200, not in the use case or repo.
- **Value-type mutation via `with(balance:)`** — preserves `Account`'s `let`-only identity.

## Pitfalls

- **`reEncryptAll()` is a no-op** — gives the false impression of key rotation.
- **In-memory only** — no real persistence, no migration, no across-launch durability.
- **Currency assumption** in `netWorthHistory` — first account's currency is taken as the answer.
- **`insert(at: 0)` audit append** — O(n). Fine at the current 200 cap, painful for any growth.
- **`@unchecked` not used, but `crypto` is a `let any CryptoServicing`** — fine if `CryptoServicing` is `Sendable` (it is). New protocols added to the actor's stored properties must conform.
- **No transaction across actors.** A `SubmitTransferUseCase` flow that needs to also touch a non-account-graph Mock (e.g. updating a beneficiary's `lastUsedAt`) cannot do so atomically across the two actors.

## TODO

- ROADMAP P0 — implement actual persistence: SwiftData (or Core Data) backed by a Keychain-held key.
- ROADMAP P0 — make `reEncryptAll()` real: iterate ciphertext records, seal with the new key, swap atomically. Or remove the method until persistence lands.
- ROADMAP P1 — add `homeCurrency` to the seed (or to a `UserPreferences`-style entity) instead of inferring from `accounts.first`.
- ROADMAP P2 — replace newest-first `insert(at: 0)` with an append + reverse-on-read or a deque.

## See also

- [03-Concurrency/02-mainactor-actors.md](../03-Concurrency/02-mainactor-actors.md) — actor mechanics, re-entrancy.
- [01-mock-repositories.md](./01-mock-repositories.md) — three Mocks delegating to this actor.
- [03-fixtures-demo-seed.md](./03-fixtures-demo-seed.md) — `SecureStoreSeed` payload.
- ROADMAP — persistence + key-rotation gaps.
