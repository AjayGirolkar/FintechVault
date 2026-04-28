---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Mock repositories

> **TL;DR** — `Data/Repositories/` ships 21 `Mock*Repository` impls — one per Domain protocol — that turn the app into a deterministic offline demo. Three different isolation strategies are used inconsistently: most account-shaped data delegates to the shared `SecureStoreActor`; `MockPaymentsRepository` is itself an `actor`; profile/beneficiary impls are plain `final class` with un-isolated mutable state. There is no real-impl swap path today (ROADMAP P0 #1) — every consumer ships with `Mock*` regardless of build flag.

## Concept

A "Mock" here is not a test mock — it is a fully featured offline implementation. It conforms to the production protocol, returns the same Domain entities, and lives behind the same `AppContainer.<x>Repository` lazy var. The Domain is unaware which side of the protocol it is talking to.

Three things a Mock provides:

1. **Deterministic seed data** — identical first-launch state every run, suitable for demos, screenshots, and UI tests.
2. **In-memory mutation** — `applyTransfer`, `add(beneficiary:)`, `pause(sip:)` actually update local state. The user sees the result immediately.
3. **Same async surface** as a remote repo — every method is `async throws`. Swap to a real network impl without touching the call site.

What Mocks do **not** provide today: persistence across launches (everything resets), backend-style auth headers, retries, or pagination cursors.

## Why it matters

- **Speed.** Fixture data + zero network = instant launches and screenshots.
- **Test stability.** Determinism eliminates flake.
- **Architecture proof.** If the app runs end-to-end on Mocks alone, the Domain → Data dependency rule actually holds.
- **Real-impl swap is easy** *in theory* — the lazy var in `AppContainer` is the only line that names both protocol and impl. ROADMAP P0 #1 finishes the wiring.

## In FinVault

### The 21 Mock impls

| Mock | Conforms to | Backing store |
|---|---|---|
| [`MockAccountsRepository`](../../FinVault/FinVault/Data/Repositories/MockAccountsRepository.swift) | `AccountsRepositorying` | `SecureStoreActor` |
| [`MockTransactionsRepository`](../../FinVault/FinVault/Data/Repositories/MockTransactionsRepository.swift) | `TransactionsRepositorying` | `SecureStoreActor` |
| [`MockAuditLogRepository`](../../FinVault/FinVault/Data/Repositories/MockAuditLogRepository.swift) | `AuditLogRepositorying` | `SecureStoreActor` |
| [`MockBillersRepository`](../../FinVault/FinVault/Data/Repositories/MockBillersRepository.swift) | `BillersRepositorying` | inline fixture |
| [`MockBeneficiariesRepository`](../../FinVault/FinVault/Data/Repositories/MockBeneficiariesRepository.swift) | `BeneficiariesRepositorying` | private `var` on `final class` |
| [`MockOffersRepository`](../../FinVault/FinVault/Data/Repositories/MockOffersRepository.swift) | `OffersRepositorying` | inline fixture |
| [`MockNotificationsRepository`](../../FinVault/FinVault/Data/Repositories/MockNotificationsRepository.swift) | `NotificationsRepositorying` | shared `NotificationsStore` reference type |
| [`MockCardsRepository`](../../FinVault/FinVault/Data/Repositories/MockCardsRepository.swift) | `CardsRepositorying` | inline fixture |
| [`MockStatementsRepository`](../../FinVault/FinVault/Data/Repositories/MockStatementsRepository.swift) | `StatementsRepositorying` | inline fixture |
| [`MockMandatesRepository`](../../FinVault/FinVault/Data/Repositories/MockMandatesRepository.swift) | `MandatesRepositorying` | mutable in-class state |
| [`MockSIPsRepository`](../../FinVault/FinVault/Data/Repositories/MockSIPsRepository.swift) | `SIPsRepositorying` | mutable in-class state |
| [`MockGoalsRepository`](../../FinVault/FinVault/Data/Repositories/MockGoalsRepository.swift) | `GoalsRepositorying` | mutable in-class state |
| [`MockPortfolioRepository`](../../FinVault/FinVault/Data/Repositories/MockPortfolioRepository.swift) | `PortfolioRepositorying` | inline fixture |
| [`MockHoldingsRepository`](../../FinVault/FinVault/Data/Repositories/MockHoldingsRepository.swift) | `HoldingsRepositorying` | derived from SIP fixtures |
| [`MockUserProfileRepository`](../../FinVault/FinVault/Data/Repositories/MockUserProfileRepository.swift) | `UserProfileRepositorying` | private `var` on `final class` |
| [`MockAddressesRepository`](../../FinVault/FinVault/Data/Repositories/MockAddressesRepository.swift) | `AddressesRepositorying` | mutable in-class state |
| [`MockPaymentsRepository`](../../FinVault/FinVault/Data/Repositories/MockPaymentsRepository.swift) | `PaymentsRepositorying` | actor-isolated `var` |
| [`MockOperatorsRepository`](../../FinVault/FinVault/Data/Repositories/MockOperatorsRepository.swift) | `OperatorsRepositorying` | inline fixture |
| [`MockTrainsRepository`](../../FinVault/FinVault/Data/Repositories/MockTrainsRepository.swift) | `TrainsRepositorying` | inline fixture |
| [`MockFlightsRepository`](../../FinVault/FinVault/Data/Repositories/MockFlightsRepository.swift) | `FlightsRepositorying` | inline fixture |
| [`MockBookingsRepository`](../../FinVault/FinVault/Data/Repositories/MockBookingsRepository.swift) | `BookingsRepositorying` | mutable in-class state |

### Three isolation strategies — pick one

The codebase shows three patterns for the same job. Each is correct in isolation; mixing is the smell.

#### Pattern A — `struct` delegating to a shared `SecureStoreActor`

```swift
struct MockAccountsRepository: AccountsRepositorying {
    let store: SecureStoreActor

    func fetchAccounts() async throws -> [Account] {
        await store.seedIfNeeded { DemoSeed.make() }
        return await store.allAccounts()
    }

    func applyTransfer(from sourceID: UUID, to destinationID: UUID, amount: Money) async throws {
        await store.seedIfNeeded { DemoSeed.make() }
        try await store.applyTransfer(from: sourceID, to: destinationID, amount: amount)
    }
}
```

(See [MockAccountsRepository.swift](../../FinVault/FinVault/Data/Repositories/MockAccountsRepository.swift).) Used by `MockAccountsRepository`, `MockTransactionsRepository`, `MockAuditLogRepository`. The struct itself has no state — actor isolation is delegated. `Sendable` is automatic. Multiple repos sharing the same actor see consistent state (a debit on accounts and a transaction insert can be ordered against each other).

This is the recommended pattern.

#### Pattern B — repository is itself an `actor`

```swift
actor MockPaymentsRepository: PaymentsRepositorying {
    private var receipts: [PaymentReceipt] = MockPaymentsRepository.seed()

    func payViaUPI(intent:amount:note:sourceAccountID:) async throws -> PaymentReceipt {
        // …
        receipts.append(receipt)
        return receipt
    }
}
```

(See [MockPaymentsRepository.swift](../../FinVault/FinVault/Data/Repositories/MockPaymentsRepository.swift).) The repo isolates its own state. `Sendable` is automatic via actor.

The downside: `MockPaymentsRepository` cannot atomically reconcile against `MockAccountsRepository`. Today neither cross-actor coordination is required, but anything that does will be awkward — separate actors must handshake to maintain invariants.

#### Pattern C — `final class` with un-isolated mutable state

```swift
final class MockUserProfileRepository: UserProfileRepositorying {
    private var profile: UserProfile = MockUserProfileRepository.seedProfile()

    func updateProfile(_ profile: UserProfile) async throws {
        self.profile = profile          // <-- not isolated
    }
}
```

(See [MockUserProfileRepository.swift](../../FinVault/FinVault/Data/Repositories/MockUserProfileRepository.swift).) The protocol requires `Sendable`. A `final class` is `Sendable` *only if* all stored properties are `let`-immutable or the class is `@unchecked Sendable`. With private mutable state and no isolation, this conformance is technically a lie — Swift 6 strict-concurrency build will reject it.

Same shape: `MockBeneficiariesRepository`, `MockMandatesRepository`, `MockSIPsRepository`, `MockGoalsRepository`, `MockAddressesRepository`, `MockBookingsRepository`.

ROADMAP-worthy: migrate Pattern C impls to Pattern A (delegate to the shared actor or a peer actor). The non-account state can live in a separate actor (`UserDataActor`) if mixing with `SecureStoreActor` would muddy responsibilities.

### Reference-shared store: `NotificationsStore`

`MockNotificationsRepository` holds a `NotificationsStore` (a class), not its own state:

```swift
lazy var notificationsStore: NotificationsStore = NotificationsStore(seed: MockNotificationsRepository.seed())
lazy var notificationsRepository: any NotificationsRepositorying = MockNotificationsRepository(store: notificationsStore)
```

(See [AppContainer.swift:43-44](../../FinVault/FinVault/DI/AppContainer.swift#L43-L44).) The store is held twice — once as the canonical instance, once injected. UI can subscribe to the store directly while the repo provides the protocol-shaped read/write surface.

This is a fourth flavor — not bad, but adds to the "pick one pattern" pressure.

### Seeds: where fixtures come from

Three sources of seed data:

1. **`DemoSeed.make()`** — `Account` / `Transaction` / `BalancePoint` graph for the secure store. See [03-fixtures-demo-seed.md](./03-fixtures-demo-seed.md).
2. **Static `seed()` on the Mock itself** — pure-Swift fixtures inline. Examples: `MockBeneficiariesRepository.seed()`, `MockPaymentsRepository.seed()`, `MockOffersRepository.activeOffers(limit:)`'s inline list.
3. **Algorithmic generation** — `DemoSeed` generates 30-day balance time-series via a sine-wobbled drift; `MockHoldingsRepository` derives holdings from the SIP fixture.

Realism is mixed. `MockUserProfileRepository.seedProfile()` ships a real-looking profile (the user's actual name "Ajay Girolkar"). `MockPaymentsRepository.seed()` ships ₹-amounts that look plausible. `DemoSeed` ships USD balances on accounts named "Everyday Checking" — a currency-mix tension that surfaces the larger `Money` mixed-currency precondition gap (P0 #6).

### Hardcoded UUIDs for stable identity

Several mocks pin UUIDs literally:

```swift
static let checkingID   = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
```

(See [DemoSeed.swift:4-6](../../FinVault/FinVault/Data/Fixtures/DemoSeed.swift#L4-L6).) Same in `MockBeneficiariesRepository.seed()`, `MockOffersRepository.activeOffers`, `MockUserProfileRepository.seedProfile`. The point is determinism: a UI test that taps "the checking account" needs to find it in the snapshot.

### Wiring

```swift
lazy var secureStore: SecureStoreActor = SecureStoreActor(crypto: cryptoService)

lazy var accountsRepository: any AccountsRepositorying = MockAccountsRepository(store: secureStore)
lazy var transactionsRepository: any TransactionsRepositorying = MockTransactionsRepository(store: secureStore)
lazy var auditLogRepository: any AuditLogRepositorying = MockAuditLogRepository(store: secureStore)

lazy var billersRepository: any BillersRepositorying = MockBillersRepository()
// … 18 more …
```

(See [AppContainer.swift:33-62](../../FinVault/FinVault/DI/AppContainer.swift#L33-L62).) Three observations:

1. **Single `secureStore` instance** shared by the three account-graph repos — invariants hold.
2. **No launch-arg gate** on any of them. ROADMAP P0 #1.
3. **All `lazy`** — first-touch construction; UI tests not exercising travel never instantiate train/flight repos.

### What "real-impl swap" looks like

The intended shape:

```swift
lazy var accountsRepository: any AccountsRepositorying = {
    if launchArguments.contains("-useRemoteRepo") {
        return RemoteAccountsRepository(
            session: pinnedSession,
            tokenProvider: tokenProvider
        )
    }
    return MockAccountsRepository(store: secureStore)
}()
```

`pinnedSession` is `PinnedURLSession`, already implemented in `Data/Networking/`. It exists, is unused. Wiring is the missing piece. Multiplied across 21 protocols.

A real `RemoteAccountsRepository` would also need a JSON DTO layer (`AccountDTO` + `init(from: AccountDTO)`) — currently nothing in the codebase shapes this. ROADMAP P0 #1 fully resolved means: 21 remote impls + DTOs + retry/error mapping.

## Best practices observed

- **Mock conforms to the production protocol** — same surface, swappable.
- **Determinism** — pinned UUIDs, fixed seed payloads, sine-wobble math instead of `Date()`-derived randomness for time-series.
- **Single `SecureStoreActor` shared across account-graph repos** — preserves cross-repo invariants.
- **`AppContainer` is the only naming site** — a one-line edit per protocol switches the whole app to real impls (when those exist).

## Pitfalls

- **Three isolation patterns mixed.** Pattern A (struct + shared actor) is the most defensible; Pattern C (`final class` mutable) breaks Swift 6 strict-concurrency `Sendable`.
- **No real impls.** Pinned URLSession exists but not used. ROADMAP P0 #1.
- **Currency inconsistency.** USD account balances + ₹-amount payment receipts in the same demo. Looks fine in screenshots, would crash on `Money` mixed-currency arithmetic in real flows. Couples to ROADMAP P0 #6.
- **Hardcoded fixtures inside use cases.** `DeleteAccountUseCase.fetchBlockingDues()` returns `["HDFC Credit card ₹12,340"]` — a Mock concern living in Domain. Should move to `MockUserProfileRepository`.
- **No persistence across launches.** Every launch re-seeds. UI tests benefit; demo users may be surprised.
- **No simulated latency or failure injection.** Mocks always succeed instantly. A `-mockLatency=500ms` or `-mockRandomFailure` launch arg would be cheap and would catch loading-state and error-handling regressions.

## TODO

- ROADMAP P0 #1 — replace each of 21 Mocks with a `Remote*` impl behind a launch-arg gate.
- ROADMAP P1 — migrate Pattern C impls (`MockUserProfileRepository`, `MockBeneficiariesRepository`, `MockMandatesRepository`, `MockSIPsRepository`, `MockGoalsRepository`, `MockAddressesRepository`, `MockBookingsRepository`) to Pattern A.
- ROADMAP P2 — add `-mockLatency` and `-mockRandomFailure` launch args for loading-state QA.
- Move `DeleteAccountUseCase.fetchBlockingDues()` fixture into `MockUserProfileRepository`.

## See also

- [02-secure-store-actor.md](./02-secure-store-actor.md) — the actor backing the account-graph Mocks.
- [03-fixtures-demo-seed.md](./03-fixtures-demo-seed.md) — `DemoSeed` shape.
- [05-Domain-Layer/02-repository-protocols.md](../05-Domain-Layer/02-repository-protocols.md) — protocols these Mocks conform to.
- [01-Architecture/03-dependency-injection.md](../01-Architecture/03-dependency-injection.md) — `AppContainer` factory pattern.
- ROADMAP — P0 #1 (real impls), Mock isolation cleanup.
