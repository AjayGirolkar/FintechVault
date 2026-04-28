---
status: stable
last-updated: 2026-04-27
covers: 848a2ce
---

# Clean Architecture in FinVault

> **TL;DR** — FinVault implements Clean Architecture in three concentric rings: pure-Swift **Domain** (entities, repository protocols, use cases, errors) at the centre; **Data** on the outside as concrete implementations (Mock repositories, Keychain, CryptoKit, URLSession, fixtures); **Presentation** on the SwiftUI side (Features + App + DesignSystem) talking only to Domain. The dependency rule — *outer rings depend on inner rings, never the reverse* — is enforced by code-review and the protocol seam, not yet by build settings.

## Concept

Clean Architecture (Uncle Bob, 2012) is a layering pattern that puts business rules at the centre and shoves IO concerns to the edge. Three properties define a "clean" boundary:

1. **Inversion of dependency**: the inner layer declares protocols; the outer layer implements them.
2. **Pure inner layer**: Domain has no UIKit, no SwiftUI, no `URLSession`, no `Keychain`, no `Foundation` types beyond `Codable`/`Hashable`/`Sendable`. It compiles on Linux without changes.
3. **Replaceability**: any outer-ring component (Mock → real backend; UIKit → SwiftUI; SQLite → Core Data) can be swapped without changing Domain.

## Why it matters in a fintech app

- **Auditability.** A regulator (or a thorough code reviewer) can read `Domain/UseCases/` in isolation and see every business operation, gated by typed errors and biometric/attest checks. No screen code obscures it.
- **Testability.** Use cases are protocol-injected; tests substitute stub repositories and stub authenticators. See [`FinVaultTests/Security/`](../../FinVault/FinVaultTests/Security/) for the pattern.
- **Platform portability.** Domain is iOS 17+ only by Swift version, not by API. It can ship to watchOS / macOS / a CLI fraud tool unchanged.
- **Refactor safety.** Replacing the SwiftUI tree with UIKit, or replacing every Mock with a `URLSession` impl, changes only Data + Presentation. Domain is untouched.

## In FinVault

### Layer 1 — Domain (`Domain/`)

```
Domain/
├── Entities/        # value types, all Codable/Hashable/Sendable
├── Repositories/    # protocols only — no concrete impls
├── UseCases/        # one type per business operation
└── Errors/VaultError.swift  # exhaustive typed errors
```

Representative slice — a use case sits over a repository protocol and an authenticator protocol:

```swift
// Domain/UseCases/SubmitTransferUseCase.swift  (signature paraphrased)
protocol SubmitTransferUseCasing {
    func submit(_ request: TransferRequest) async throws -> TransferReceipt
}

struct SubmitTransferUseCase: SubmitTransferUseCasing {
    let accountsRepository: any AccountsRepositorying
    let transactionsRepository: any TransactionsRepositorying
    let auditLog: any AuditLogRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let appAttestService: any AppAttestServicing
    func submit(...) async throws -> TransferReceipt { /* gate, persist, audit */ }
}
```

All five collaborators are protocols. Domain knows **nothing** about Keychain, CryptoKit, URLSession, or SwiftUI.

### Layer 2 — Data (`Data/`)

```
Data/
├── Repositories/    # Mock* impls of every Domain protocol
├── Security/        # KeychainService, BiometricAuthenticator, AppAttestService, CryptoService
├── Networking/      # CertificatePinningValidator, PinnedURLSessionDelegate, RetryPolicy
├── Persistence/     # SecureStoreActor + Models
└── Fixtures/        # DemoSeed + JSON
```

Each concrete here implements a Domain protocol. Today every repository is `Mock*`. Replacing one is additive: add `URLSessionAccountsRepository: AccountsRepositorying` and swap the line in `AppContainer`.

### Layer 3 — Presentation (`Features/`, `App/`, `DesignSystem/`)

ViewModels hold use-case protocols (not concrete types). Coordinators hold an `AppContainer` reference and pull pre-wired use cases via factory methods. Views hold ViewModels. Nothing in Presentation imports anything from `Data/`.

### The dependency rule, visualized

```
┌──────────────────────────────────────────────────────────────┐
│ Presentation                                                 │
│ Features/, App/FinVaultApp.swift, App/AppCoordinator.swift   │
│  • depends on Domain protocols                               │
└─────────────┬────────────────────────────────────────────────┘
              │ imports types from
              ▼
┌──────────────────────────────────────────────────────────────┐
│ Domain                                                       │
│ Domain/Entities, Repositories (protocols), UseCases, Errors  │
│  • pure Swift, no platform imports                           │
└─────────────▲────────────────────────────────────────────────┘
              │ implements protocols defined in
              │
┌──────────────────────────────────────────────────────────────┐
│ Data                                                         │
│ Data/Repositories (Mock*), Security, Networking, Persistence │
│  • depends on Foundation, CryptoKit, LocalAuthentication, …  │
└──────────────────────────────────────────────────────────────┘
```

Read this diagram top-down: Presentation imports Domain, Data implements Domain. **Presentation never imports Data; Data never imports Presentation.** `AppContainer` is the only place where Data types are named — it composes them and exposes them to Presentation as `any DomainProtocol`.

## Best practices used

- **`any` existentials, not concrete types**, on every collaborator: `any AccountsRepositorying`, `any BiometricAuthenticating`. Lets the container swap impls without touching call sites.
- **One use case = one operation.** No "service" classes with 20 methods. Listing use cases in `Domain/UseCases/` is a project map.
- **Errors are exhaustive enums** ([`VaultError`](../../FinVault/FinVault/Domain/Errors/VaultError.swift)) — 13 nested failure enums, each providing `userMessage` + `technicalReason`. Caller switches exhaustively; new failure modes force a compile error.
- **Sendable values everywhere in Domain.** Entities are `struct + Codable + Hashable + Sendable` so they cross actor boundaries safely.
- **Repositories are async, not Combine.** `func fetch(...) async throws -> Account` — composable with `Task`, cancelable, no subscription bookkeeping.

## Pitfalls

- **`@Observable` on a Domain type leaks SwiftUI into Domain.** Keep `@Observable` on ViewModels and Coordinators only. Entities are plain values.
- **A use case that takes a `URL` or a `URLSession` is broken.** It should take a repository protocol whose implementation knows about URLs.
- **A view that calls a repository directly skips the use case.** This is the most common Clean-Architecture mistake; in FinVault it never happens — search `Features/` for `Repositorying` and you'll find none, only `UseCasing`.
- **Cross-tab calls into another coordinator's state.** Forbidden — go through `RootTabCoordinator`. See [`04-navigation.md`](./04-navigation.md).

## TODO (production gaps from this doc)

- Replace every `Mock*Repository` with a real backend impl (P0).
- Add a SwiftLint custom rule (or split into SPM packages) to make `import` of `Data/*` from `Features/*` a build error (P1).
- Move `Domain/` into its own SPM package so the boundary is structural, not conventional (P1).

## See also

- [`02-mvvm-coordinator.md`](./02-mvvm-coordinator.md) — how Presentation is structured.
- [`03-dependency-injection.md`](./03-dependency-injection.md) — how the three layers are wired together.
- [`Requirement/01-architecture-delta.md`](../../../Requirement/01-architecture-delta.md) — original spec.
- Apple — [Architecting Your App for the Open Web Platform](https://developer.apple.com/documentation/swift) (general Swift docs).
