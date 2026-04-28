---
status: stable
last-updated: 2026-04-27
covers: 848a2ce
---

# Dependency Injection

> **TL;DR** — FinVault uses a single hand-rolled container, [`AppContainer`](../../FinVault/FinVault/DI/AppContainer.swift), instantiated once in `FinVaultApp.init`. It is `@MainActor final class`. Long-lived collaborators (services, repositories) are exposed as `lazy var` properties typed as `any Domain.Protocol`. Per-flow objects (use cases, coordinators) are exposed as `make…()` factories that compose those lazy vars. Launch arguments (`-uiTest`, `-fakeBiometricSuccess`, `-fakeBiometricFailure`) flip stub adapters in. No third-party DI library, no `@Inject` macros, no resolver.

## Concept

Dependency Injection means: a type doesn't reach out for its collaborators, it receives them. Three flavors exist on iOS:

1. **Constructor injection** — collaborators are init parameters. *FinVault uses this for everything.*
2. **Property injection** — set after init via assignment. Required by some Apple APIs (e.g. `UIViewController` storyboard wiring); not used in FinVault.
3. **Service locator** — a singleton resolver. *Anti-pattern in modern Swift; not used.*

A **Composition Root** is the one place in the app where concrete types are named and wired. `AppContainer` is FinVault's composition root. Everywhere else types are referred to as `any DomainProtocol`.

## Why it matters

- **Tests don't need a backend.** Substitute `MockBiometricAuthenticator` for `BiometricAuthenticator`. The use case under test never knew the difference.
- **Launch-arg switches are easy.** `-fakeBiometricSuccess` returns a stub from the container; the rest of the app sees the same `any BiometricAuthenticating` type. UI tests run hermetically.
- **No reflection magic.** No 3rd-party DI library means crashes never come from "container failed to resolve `Foo`". Swift's compile-time graph is the truth.
- **Lazy graphs save memory.** Heavy collaborators (encrypted store, attest service) only spin up when first needed.
- **No singletons.** `AppContainer` itself is owned by `FinVaultApp`; on logout the container could be discarded along with all caches if needed.

## In FinVault

### Container shape

[`DI/AppContainer.swift:1-13`](../../FinVault/FinVault/DI/AppContainer.swift#L1-L13):

```swift
@MainActor
final class AppContainer {
    let launchArguments: Set<String>
    init(launchArguments: [String] = CommandLine.arguments) {
        self.launchArguments = Set(launchArguments)
    }
    var isUITesting: Bool { launchArguments.contains("-uiTest") }
    var fakeBiometricSuccess: Bool { launchArguments.contains("-fakeBiometricSuccess") }
    var fakeBiometricFailure: Bool { launchArguments.contains("-fakeBiometricFailure") }
    ...
}
```

`@MainActor` because the container is constructed and accessed from `FinVaultApp.init` (main actor) and is mutated lazily on the main actor by SwiftUI.

### Three DI techniques in one file

#### 1. `lazy var` for shared singletons-of-the-graph

[`DI/AppContainer.swift:15-22`](../../FinVault/FinVault/DI/AppContainer.swift#L15-L22):

```swift
lazy var keychainService: any KeychainServicing = KeychainService()
lazy var cryptoService:   any CryptoServicing   = CryptoService(keychain: keychainService)

lazy var biometricAuthenticator: any BiometricAuthenticating = {
    if fakeBiometricSuccess { return StubBiometricAuthenticator(mode: .alwaysSucceed) }
    if fakeBiometricFailure { return StubBiometricAuthenticator(mode: .alwaysFail(.biometric(.authenticationFailed))) }
    return BiometricAuthenticator(keychain: keychainService)
}()
```

Three things to notice:

- **Type is the protocol** (`any KeychainServicing`), not the concrete class. Call sites never see `KeychainService`.
- **`lazy`** ensures one instance per container, created on first read. Re-reads return the same instance — equivalent to a singleton scoped to the container's lifetime.
- **Closure-style `lazy`** lets us branch on launch args at construction time without writing a real factory method.

#### 2. `lazy var` for repositories — all `Mock*` today

[`DI/AppContainer.swift:35-62`](../../FinVault/FinVault/DI/AppContainer.swift#L35-L62) declares 19 repositories, every one `Mock*`. Replacing one with a real impl is a single-line change:

```swift
// today:
lazy var accountsRepository: any AccountsRepositorying = MockAccountsRepository(store: secureStore)
// tomorrow:
lazy var accountsRepository: any AccountsRepositorying = URLSessionAccountsRepository(session: pinnedSession)
```

No call site changes.

#### 3. `func make…()` factories for per-flow types

Use cases and coordinators are *not* shared singletons — each call returns a fresh instance composed from the lazy vars above:

```swift
func makeSubmitTransferUseCase() -> any SubmitTransferUseCasing {
    SubmitTransferUseCase(
        accountsRepository:     accountsRepository,
        transactionsRepository: transactionsRepository,
        auditLog:               auditLogRepository,
        biometricAuthenticator: biometricAuthenticator,
        appAttestService:       appAttestService
    )
}
```

A coordinator calls `container.makeSubmitTransferUseCase()` when it builds the relevant ViewModel. The use case is value-type-cheap (a `struct` with five `any` references), so creating a new one per screen is fine.

### Wiring path through the app

```
FinVaultApp.init
   │ creates AppContainer
   │ creates UserPreferences
   ▼
AppCoordinator(container:, preferences:)
   │ holds AppContainer
   │ on demand: container.make…UseCase()
   ▼
ViewModel(useCase: …, onSelect…: {…})
   │ holds use-case protocols + closures
   ▼
View   (reads VM state via @Bindable)
```

`AppContainer` is never passed *into* a ViewModel. Only coordinators see it. ViewModels see only the protocols they actually use.

### Launch-arg switches

| Argument | Effect |
|---|---|
| `-uiTest` | Skips onboarding, returns degraded `StubAppAttestService`. |
| `-fakeBiometricSuccess` | Replaces `BiometricAuthenticator` with `StubBiometricAuthenticator(.alwaysSucceed)`. |
| `-fakeBiometricFailure` | Replaces with `StubBiometricAuthenticator(.alwaysFail(...))`. |

Set in the UI-test scheme. Production app never sees them — `CommandLine.arguments` doesn't contain them on a real launch.

## Best practices used

- **One container per app, owned by `@main`.** `FinVaultApp.init` is the only place it's constructed.
- **Every collaborator typed as `any DomainProtocol`** so call sites can't accidentally peek at concrete behaviour.
- **Lazy + closure init for branching** (biometric authenticator, attest service) — readable and side-effect-free until first read.
- **Factory methods for ephemeral objects** (use cases, coordinators) — keeps per-screen state on per-screen instances.
- **No `static` shared instances anywhere.** The closest is `Logger.app` etc., but those are stateless `OSLog` handles.

## Pitfalls

- **Hidden DI via `EnvironmentObject` or `@Environment(\.someService)`.** Forbidden. Environment is reserved for `AppCoordinator` + `UserPreferences` — both UI-state holders, not services.
- **Using `lazy var` for use cases.** Wrong — a use case carries no state and should compose freely. Use `make…()`.
- **Putting a service in `Shared/`.** `Shared/` is for value types and platform wrappers (Logger, Money, Haptics). Anything that holds state lives in `Data/`.
- **Reaching into `container` from a ViewModel.** ViewModels take protocols; never `container`. (Coordinators are the only consumers of `container`.)
- **Forgetting `@MainActor`.** `lazy var` on `@MainActor` types must itself be on `@MainActor`. `AppContainer` is `@MainActor`, propagating correctly.

## TODO (production gaps from this doc)

- Migrate to per-feature SPM packages, each with its own `Container` (P1). Today everything lives in one container — fine for the size, but a barrier to true module isolation.
- Add a "real" backend `URLSessionAccountsRepository` (and 18 siblings) behind launch-arg switch `-useRemoteRepo` — already discussed in [`Requirement/01-architecture-delta.md`](../../../Requirement/01-architecture-delta.md) (P0).
- Consider scoping a separate `SessionContainer` (not just app container) so logout discards the secure store + repository caches atomically (P2).

## See also

- [`02-mvvm-coordinator.md`](./02-mvvm-coordinator.md) — coordinators are the consumers of `AppContainer`.
- [`Domain/UseCases/`](../../FinVault/FinVault/Domain/UseCases/) — the things `make…()` returns.
- Apple — [Composition over inheritance with `any` and `some`](https://developer.apple.com/videos/play/wwdc2022/110353/) (concept reference).
