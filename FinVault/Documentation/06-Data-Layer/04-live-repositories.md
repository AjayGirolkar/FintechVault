---
status: living
last-updated: 2026-05-01
covers: 90c68dc
---

# Live repositories

> **TL;DR** — `Data/Repositories/` now includes 15 `Live*Repository` structs that finally give the app a backend-backed implementation path for a large part of the Domain. `AppContainer` switches between these and the existing mocks using `-liveAPI` or `FINVAULT_USE_LIVE_API=1`. The new repos are intentionally thin and mostly just delegate to `APIClient` + endpoint enums, but the migration is only partial: `auditLog`, `payments`, `operators`, `trains`, `flights`, and `bookings` remain mock-only, and the live repos decode JSON directly into Domain entities without a DTO layer.

## Concept

A repository is the boundary where the app stops thinking in terms of transport and starts thinking in terms of Domain entities. The new `Live*Repository` types keep that contract:

- callers still depend on `any AccountsRepositorying`, `any GoalsRepositorying`, etc.
- the repository still returns Domain entities (`Account`, `Transaction`, `PortfolioSnapshot`, ...)
- only the implementation changed from in-memory fixtures to `APIClient`

This is the production-facing mirror of the `Mock*Repository` strategy documented in [01-mock-repositories.md](./01-mock-repositories.md).

## Why it matters

- **The protocol abstraction now has real leverage.** The app can run against fixtures or a backend without changing use cases or view models.
- **Repository responsibilities got narrower.** Transport, retry, and fixture loading live in `APIClient`, not in every repository.
- **Session 5 networking scaffolding is now actually used.** The codebase is no longer purely mock-driven.
- **The remaining mock-only areas are easier to see.** The migration boundary is explicit in `AppContainer`.

## In FinVault

### The switch in `AppContainer`

`AppContainer` now computes:

```swift
var useLiveAPI: Bool {
    launchArguments.contains("-liveAPI") ||
    ProcessInfo.processInfo.environment["FINVAULT_USE_LIVE_API"] == "1"
}
```

and then wires repositories like:

```swift
lazy var accountsRepository: any AccountsRepositorying = {
    useLiveAPI
        ? LiveAccountsRepository(apiClient: apiClient) as any AccountsRepositorying
        : MockAccountsRepository(store: secureStore) as any AccountsRepositorying
}()
```

This is the right place for the mode switch. Use cases and views stay completely unaware of where data came from.

### What is live today

There are currently **15** live implementations:

| Live repository | Protocol | Endpoint family used |
|---|---|---|
| `LiveAccountsRepository` | `AccountsRepositorying` | `AccountsEndpoint` |
| `LiveTransactionsRepository` | `TransactionsRepositorying` | `TransactionsEndpoint` |
| `LiveBillersRepository` | `BillersRepositorying` | `PaymentsEndpoint` |
| `LiveBeneficiariesRepository` | `BeneficiariesRepositorying` | `ProfileEndpoint` |
| `LiveOffersRepository` | `OffersRepositorying` | `PaymentsEndpoint` |
| `LiveNotificationsRepository` | `NotificationsRepositorying` | `NotificationsEndpoint` |
| `LiveCardsRepository` | `CardsRepositorying` | `CardsEndpoint` |
| `LiveStatementsRepository` | `StatementsRepositorying` | `CardsEndpoint` |
| `LiveMandatesRepository` | `MandatesRepositorying` | `CardsEndpoint` |
| `LiveSIPsRepository` | `SIPsRepositorying` | `PortfolioEndpoint` |
| `LiveGoalsRepository` | `GoalsRepositorying` | `PortfolioEndpoint` |
| `LivePortfolioRepository` | `PortfolioRepositorying` | `PortfolioEndpoint` |
| `LiveHoldingsRepository` | `HoldingsRepositorying` | `PortfolioEndpoint` |
| `LiveUserProfileRepository` | `UserProfileRepositorying` | `ProfileEndpoint` |
| `LiveAddressesRepository` | `AddressesRepositorying` | `ProfileEndpoint` |

This covers most dashboard, accounts, cards, profile, wealth, and notification reads plus several mutations.

### What is still mock-only

Even in live mode, these repositories still stay on the mock path:

- `auditLogRepository`
- `paymentsRepository`
- `operatorsRepository`
- `trainsRepository`
- `flightsRepository`
- `bookingsRepository`

That means `-liveAPI` currently enables a **mixed runtime**, not a fully backend-backed app. Some tabs and flows talk to the network while others remain deterministic local data.

### Implementation style

The live repos are intentionally thin. Most look like:

```swift
struct LiveGoalsRepository: GoalsRepositorying {
    private let apiClient: APIClient

    func fetchAll() async throws -> [FinancialGoal] {
        try await apiClient.request(PortfolioEndpoint.goals)
    }
}
```

That is good repository design: protocol translation with minimal transport leakage.

The few places that add logic do so to preserve protocol semantics across both modes:

- `LiveAccountsRepository.balanceHistory` and `netWorthHistory` use `.suffix(days)` even after asking the endpoint for `days`
- `LiveBillersRepository.billers(in:)` applies a client-side category filter because mock fixtures return all billers
- `LiveOffersRepository.activeOffers(limit:)` and `LiveTransactionsRepository.transactions(for:limit:)` use `prefix(limit)` for the same reason
- `LiveCardsRepository.fetchDetail`, `LiveMandatesRepository.fetchDetail`, and `LiveSIPsRepository.fetchDetail` fetch the list endpoint and then search client-side because there is no dedicated detail endpoint

These are pragmatic bridges, but they also expose where the backend surface is still incomplete.

### Domain entities now form part of the wire contract

The live repos depend on many Domain entities being `Codable`. That is now true for a large portion of `Domain/Entities/`, including:

- accounts and transactions
- cards, mandates, and statements
- user profile, addresses, support tickets, payment preferences
- beneficiaries, offers, saved bills, notifications
- wealth models such as `AssetClassSummary`, `Holding`, `SIP`, `FinancialGoal`, and `PortfolioSnapshot`

This unlocked very fast live-repo implementation, but it also means backend JSON shape and Domain shape are tightly coupled.

### Relationship to mock repositories

The app now has two parallel repository families:

- **Mocks** — deterministic demo/offline behavior, some backed by `SecureStoreActor`
- **Live repos** — transport adapters backed by `APIClient`

This is a healthy evolution of the original architecture. The main thing still missing is parity: every protocol should have both paths, or the app should very clearly scope which surfaces live mode supports.

## Best practices observed

- **Mode switch stays in DI**, not in views or use cases.
- **Repositories remain small** and focused on protocol semantics.
- **`APIClient` is injected once** rather than recreated per repository.
- **Client-side compatibility shims are explicit** where mock/live semantics differ.
- **The same Domain protocols still drive everything**, so the migration does not leak upward.

## Pitfalls

- **Live mode is only partial.** Some flows remain mock-only even when the flag says "live".
- **No DTO boundary exists.** The wire format is coupled directly to Domain entities.
- **Several "detail" methods are list fetches in disguise.** That is acceptable for scaffolding but not ideal for scale or latency.
- **Audit logging is disconnected from live mode.** User actions can hit a real backend while audit persistence still stays local/mock.
- **`PaymentsEndpoint` exists even though `paymentsRepository` is still mock-only.** The transport scaffold is ahead of repository adoption in that area.

## TODO

- ROADMAP P0 #1 — finish the migration so live mode does not mix real and mock repositories.
- ROADMAP P1 #81 — add DTO/mapping layer between backend JSON and Domain entities.

## Change log

- 2026-05-01 — Added documentation for the new `Live*Repository` layer and the `AppContainer` live/mock switch.

## See also

- [01-mock-repositories.md](./01-mock-repositories.md) — the existing offline/demo repository family.
- [../08-Networking/03-api-client-endpoints.md](../08-Networking/03-api-client-endpoints.md) — transport layer used by all live repos.
- [../05-Domain-Layer/02-repository-protocols.md](../05-Domain-Layer/02-repository-protocols.md) — protocol surfaces these implementations satisfy.
- [../05-Domain-Layer/01-entities.md](../05-Domain-Layer/01-entities.md) — Domain types now decoded directly from live JSON.
