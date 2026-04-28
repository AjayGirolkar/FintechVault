---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Repository protocols

> **TL;DR** — `Domain/Repositories/` defines 21 Sendable protocols, one per data area, named with the `*Repositorying` gerund. Each describes "what the Domain wants to read or write" in pure-Foundation entities. Every method is `async throws`. Implementations live in `Data/Repositories/` (`Mock*…` today, real impls TBD per ROADMAP P0 #1). Use cases hold protocol existentials (`any AccountsRepositorying`); the swap from Mock to real happens in `AppContainer` and is invisible to the Domain.

## Concept

A repository in Clean Architecture is an interface owned by the Domain layer:

```
Domain ──── declares ────▶  AccountsRepositorying       (protocol)
   ▲                                  ▲
   │                                  │ conforms
   │                          MockAccountsRepository    (Data)
   │                          RemoteAccountsRepository  (Data, future)
   │
   └── consumes ───── any AccountsRepositorying
                       (LoadDashboardUseCase, SubmitTransferUseCase, …)
```

The protocol's location matters: it is in `Domain/`, not `Data/`. This is the dependency-inversion that lets Domain stay free of `URLSession`, `KeychainService`, JSON parsing, etc. — see [01-Architecture/01-clean-architecture.md](../01-Architecture/01-clean-architecture.md).

## Why it matters

- **Two impls, same call site.** Today's `Mock*` is a deterministic in-memory fixture. Tomorrow's `Remote*` is a `PinnedURLSession` JSON client. The use case never sees the difference.
- **Test ergonomics.** A use case test injects a stub conforming to the protocol — no network, no keychain, no actor.
- **Compiler-enforced layering.** `Data/` imports `Domain/`. `Domain/` does not import `Data/`. A real-impl swap is a one-line change in `AppContainer`.

## In FinVault

### The 21 protocols

Grouped by domain area. Each is `: Sendable`, every method is `async throws`.

#### Money & accounts (4)

| Protocol | Purpose |
|---|---|
| [`AccountsRepositorying`](../../FinVault/FinVault/Domain/Repositories/AccountsRepository.swift) | accounts list, balance/net-worth history, atomic transfer apply |
| [`TransactionsRepositorying`](../../FinVault/FinVault/Domain/Repositories/TransactionsRepository.swift) | per-account transaction list, append |
| [`CardsRepositorying`](../../FinVault/FinVault/Domain/Repositories/CardsRepository.swift) | credit cards, PAN reveal, recent txns per card |
| [`StatementsRepositorying`](../../FinVault/FinVault/Domain/Repositories/StatementsRepository.swift) | statements list per account |

#### Payments & bills (4)

| Protocol | Purpose |
|---|---|
| [`PaymentsRepositorying`](../../FinVault/FinVault/Domain/Repositories/PaymentsRepository.swift) | UPI send/collect, bill payment, recharge, history |
| [`BillersRepositorying`](../../FinVault/FinVault/Domain/Repositories/BillersRepository.swift) | biller catalog, saved bills, fetch bill |
| [`OperatorsRepositorying`](../../FinVault/FinVault/Domain/Repositories/OperatorsRepository.swift) | mobile operators, recharge plan listing |
| [`MandatesRepositorying`](../../FinVault/FinVault/Domain/Repositories/MandatesRepository.swift) | autopay mandates create/revoke |

#### Travel (3)

| Protocol | Purpose |
|---|---|
| [`TrainsRepositorying`](../../FinVault/FinVault/Domain/Repositories/TrainsRepository.swift) | station search, train search, fares |
| [`FlightsRepositorying`](../../FinVault/FinVault/Domain/Repositories/FlightsRepository.swift) | airport search, flight search, fares |
| [`BookingsRepositorying`](../../FinVault/FinVault/Domain/Repositories/BookingsRepository.swift) | persisted train/flight bookings |

#### Wealth (4)

| Protocol | Purpose |
|---|---|
| [`PortfolioRepositorying`](../../FinVault/FinVault/Domain/Repositories/PortfolioRepository.swift) | top-level portfolio snapshot |
| [`HoldingsRepositorying`](../../FinVault/FinVault/Domain/Repositories/HoldingsRepository.swift) | holdings per asset class, holding detail |
| [`SIPsRepositorying`](../../FinVault/FinVault/Domain/Repositories/SIPsRepository.swift) | SIP list, pause/resume/cancel |
| [`GoalsRepositorying`](../../FinVault/FinVault/Domain/Repositories/GoalsRepository.swift) | financial goals CRUD |

#### Profile & beneficiaries (3)

| Protocol | Purpose |
|---|---|
| [`UserProfileRepositorying`](../../FinVault/FinVault/Domain/Repositories/UserProfileRepository.swift) | profile, payment preferences, support tickets, account deletion |
| [`AddressesRepositorying`](../../FinVault/FinVault/Domain/Repositories/AddressesRepository.swift) | address list CRUD |
| [`BeneficiariesRepositorying`](../../FinVault/FinVault/Domain/Repositories/BeneficiariesRepository.swift) | beneficiaries CRUD, favourites, recent payees |

#### Cross-cutting (3)

| Protocol | Purpose |
|---|---|
| [`AuditLogRepositorying`](../../FinVault/FinVault/Domain/Repositories/AuditLogRepository.swift) | append + read recent audit events |
| [`OffersRepositorying`](../../FinVault/FinVault/Domain/Repositories/OffersRepository.swift) | active marketing offers |
| [`NotificationsRepositorying`](../../FinVault/FinVault/Domain/Repositories/NotificationsRepository.swift) | in-app notifications, unread counts |

### The shape: typical protocol

```swift
protocol AccountsRepositorying: Sendable {
    func fetchAccounts() async throws -> [Account]
    func balanceHistory(for accountID: UUID, days: Int) async throws -> [BalancePoint]
    func netWorthHistory(days: Int) async throws -> [BalancePoint]
    func applyTransfer(from sourceID: UUID, to destinationID: UUID, amount: Money) async throws
}
```

(See [AccountsRepository.swift](../../FinVault/FinVault/Domain/Repositories/AccountsRepository.swift).) Five things to notice:

1. **`Sendable` constraint** — implementations cross actor boundaries (Mock impls hold `SecureStoreActor` references; future remote impls will hold `URLSession`).
2. **`async throws` on every method** — the Domain assumes I/O is asynchronous and fallible. A synchronous impl simply does not `await`; the call site is unchanged.
3. **Returns Domain entities** — never DTOs, never `Data`. Translation is the impl's job.
4. **Methods read like English sentences** — `fetchAccounts`, `balanceHistory(for:days:)`, `applyTransfer(from:to:amount:)`. The protocol *is* the API.
5. **No batching/pagination yet.** A real-money product needs cursors and partial fetches; that is in P1 deferred until backend semantics are known.

### Naming convention: `*Repositorying`

Why the gerund? Two reasons:

1. **Avoid clashing with concrete types named after the entity.** A bare `protocol AccountsRepository` plus `struct MockAccountsRepository: AccountsRepository` works, but the moment you have *two* impls (`MockAccountsRepository`, `RemoteAccountsRepository`) the protocol name no longer reads as the abstract role.
2. **`*ing` reads as "the act of being a repository"** — a behavior contract — distinct from "a particular repository instance".

Apple's standard library uses the same trick (`Encoding`, `Sequence`, `Collection` are not "the encoder" or "the sequence"). The convention is **mandatory** for new protocols in this codebase.

### How a use case consumes a protocol

```swift
struct LoadDashboardUseCase: LoadDashboardUseCasing {
    let accountsRepository: any AccountsRepositorying

    func execute() async throws -> DashboardSnapshot {
        let accounts = try await accountsRepository.fetchAccounts()
        let trend = try await accountsRepository.netWorthHistory(days: 30)
        // …
    }
}
```

(See [LoadDashboardUseCase.swift](../../FinVault/FinVault/Domain/UseCases/LoadDashboardUseCase.swift).) The use case stores `any AccountsRepositorying` — an existential. It does not know whether the impl is `MockAccountsRepository`, a future `RemoteAccountsRepository`, or a `StubAccountsRepository` from a unit test. See [02-Swift-Language/01-swift-essentials.md](../02-Swift-Language/01-swift-essentials.md) for `any` vs `some`.

### Wiring: protocol → impl

```swift
// inside AppContainer
lazy var accountsRepository: any AccountsRepositorying =
    MockAccountsRepository(store: secureStore)
```

(See [AppContainer.swift:35](../../FinVault/FinVault/DI/AppContainer.swift#L35).) This is the *only* line in the codebase that names both sides. Every consumer asks `container.accountsRepository`. The real-vs-mock swap is a one-line change here.

ROADMAP P0 #1 is to make this swap launch-arg gated:

```swift
lazy var accountsRepository: any AccountsRepositorying = {
    if launchArguments.contains("-useRemoteRepo") {
        return RemoteAccountsRepository(session: pinnedSession)
    }
    return MockAccountsRepository(store: secureStore)
}()
```

The 21 protocols all need this treatment.

### Read vs write split

A subtle pattern: many protocols don't separate reads from writes. `BeneficiariesRepositorying.add(_:)`, `update(_:)`, `remove(id:)`, and `fetchAll()` all live on the same protocol. For a fintech with stricter security review, splitting would be defensible — read protocols can be granted to more callers than write protocols, and CQRS (Command/Query Responsibility Segregation) becomes natural. Not yet done. Acceptable scope for now.

### Cross-protocol coupling

A handful of protocols return entities that compose other entities:

- `BillersRepositorying.fetchBill` returns `BillFetchResult`, which references `billerID: UUID` (foreign key into `Biller`).
- `PaymentsRepositorying.payViaUPI` returns `PaymentReceipt` with `sourceAccountSuffix: String` — a denormalized snapshot of an `Account`.

This is intentional: each protocol's return type is the *exact* shape its caller needs, not a fully-joined view of the world. Joins happen in use cases.

## Best practices observed

- **One protocol per data area** — bounded, named, owned.
- **`*Repositorying` gerund** consistently applied across all 21 protocols.
- **`Sendable` everywhere** — all 21 protocols inherit from it, all entities returned are `Sendable`.
- **`async throws`** uniformly on every method — no synchronous escape hatch.
- **Existential storage in use cases** — `any *Repositorying` not generic `R: *Repositorying` — keeps use case signatures readable.

## Pitfalls

- **No real impls.** Every consumer is shipped with `Mock*`. ROADMAP P0 #1.
- **No pagination/cursor pattern.** A real `TransactionsRepositorying` needs `func transactions(accountID:, before:Date?, limit:Int) -> (page: [Transaction], cursor: String?)`. Today: nothing. Adding this later is a breaking change in the protocol.
- **No retry/backoff signal.** Repositories throw `VaultError` on failure but the caller cannot distinguish "transient" from "fatal". A future `RetryPolicy` (already exists in `Data/Networking/RetryPolicy.swift`) needs to be plumbed into the contract — open question whether that is repo-internal or surfaced.
- **Mocks built on different concurrency primitives.** Some Mock impls are `struct` + delegate-to-actor (`MockAccountsRepository`); some are `actor` themselves (`MockPaymentsRepository`); some are `final class` (`MockUserProfileRepository`, `MockBeneficiariesRepository`). The latter is *not* `Sendable`-correct on a strict-concurrency build. ROADMAP-worthy.

## TODO

- ROADMAP P0 #1 — real-impl swap path for all 21.
- ROADMAP P1 — pagination/cursor pattern in transaction-shaped protocols.
- ROADMAP P2 — pick one Mock isolation pattern (recommended: struct + delegate to a single shared actor) and migrate the `final class` and standalone-`actor` outliers to it. (See [01-mock-repositories.md](../06-Data-Layer/01-mock-repositories.md).)

## See also

- [01-Architecture/01-clean-architecture.md](../01-Architecture/01-clean-architecture.md) — protocols belong to Domain by design.
- [01-Architecture/03-dependency-injection.md](../01-Architecture/03-dependency-injection.md) — `AppContainer` wires impls.
- [03-use-cases.md](./03-use-cases.md) — consumers of these protocols.
- [06-Data-Layer/01-mock-repositories.md](../06-Data-Layer/01-mock-repositories.md) — current Mock impl strategy and inconsistencies.
