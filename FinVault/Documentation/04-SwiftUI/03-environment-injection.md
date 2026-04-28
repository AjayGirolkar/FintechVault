---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Environment injection

> **TL;DR** — Two things go through SwiftUI's `@Environment`: `AppCoordinator` (the global navigator) and `UserPreferences` (the global UI-state holder). Everything else — repositories, use cases, security services — flows through `AppContainer` factory methods that build a fully-wired ViewModel for each screen. The rule: `@Environment` is for cross-cutting *UI* state read by many views; `AppContainer` is for *services* that ViewModels depend on.

## Concept

SwiftUI's environment is a typed dictionary propagated down the view tree. iOS 17+ supports two flavors:

- **`.environment(\.someKey, value)`** — keyed by an `EnvironmentKey`. Used for built-in values (`\.scenePhase`, `\.locale`, `\.colorScheme`).
- **`.environment(observableObject)`** — keyed by the observable's *type*. Used for `@Observable` references the framework should track.

Reading side:

- **`@Environment(\.scenePhase) var scenePhase`** — keyed.
- **`@Environment(SomeObservable.self) var x`** — type-keyed observable.

The wrong tool for service injection: a Domain layer that imports SwiftUI is upside down.

## Why it matters

- **`@Environment` makes a value reachable from any descendant** without parameter drilling — perfect for "the navigator" or "the preferences object".
- **`AppContainer` keeps Domain free of SwiftUI imports.** Use cases and repositories live in pure Swift; pulling them through `@Environment` would drag SwiftUI into the Domain layer.
- **Test surface stays small.** A ViewModel test instantiates the VM with use-case stubs. It doesn't need a SwiftUI environment.

## In FinVault

### What goes into the environment

Two values, both `@Observable @MainActor final class`:

- [`AppCoordinator`](../../FinVault/FinVault/App/AppCoordinator.swift) — global navigation state.
- [`UserPreferences`](../../FinVault/FinVault/Shared/UserPreferences.swift) — `hideAmounts`, `theme`, `lockTimer`, notification toggles, etc.

Both are placed at the `WindowGroup` level:

```swift
WindowGroup {
    RootView()
        .environment(coordinator)
        .environment(preferences)
        .task { coordinator.handleAppLaunched() }
}
```

(See [`FinVaultApp.swift:15-22`](../../FinVault/FinVault/App/FinVaultApp.swift#L15-L22).)

Reading side, anywhere down the tree:

```swift
@Environment(AppCoordinator.self) private var coordinator
@Environment(UserPreferences.self) private var preferences
```

### What does *not* go into the environment

Everything else:

- Repositories (`AccountsRepositorying`, `TransactionsRepositorying`, …).
- Use cases (`SubmitTransferUseCasing`, `LoadHomeSnapshotUseCasing`, …).
- Security services (`KeychainService`, `BiometricAuthenticator`, `AppAttestService`, `CryptoService`).
- The `SecureStoreActor`.

These flow through `AppContainer` factory methods:

```swift
// inside AppCoordinator
func homeViewModel() -> HomeTabViewModel {
    HomeTabViewModel(
        useCase: container.makeLoadHomeSnapshotUseCase(),
        preferences: preferences,
        onTapAccount: { [weak self] id in self?.selectAccount(id) },
        …
    )
}
```

The view receives a fully-wired VM and treats it as opaque:

```swift
HomeTabView(viewModel: coordinator.homeViewModel())
```

Note that `preferences` is *also* injected into the VM constructor, even though it is in the environment. The VM is a non-View type and reads `preferences` outside any render context (e.g. in `reload()` to apply `dismissedOfferIDs`). It cannot use `@Environment`. A separate path-through is correct.

### Why preferences ends up in *both* places

- The view side reads `@Environment(UserPreferences.self)` to render UI controls (toggle for `hideAmounts`, theme picker).
- The VM side receives it as a parameter to read inside `async` work (filtering offers, building greeting strings).

This is intentional: preferences is shared UI state that crosses the View ↔ VM boundary. The single `UserPreferences` instance lives at the App entry point ([`FinVaultApp.swift:9-13`](../../FinVault/FinVault/App/FinVaultApp.swift#L9-L13)) and is referenced from both sides — environment-injected to views, parameter-injected to VMs.

### Built-in environment values

Used in two places:

- **`\.scenePhase`** in [`FinVaultApp.swift:27`](../../FinVault/FinVault/App/FinVaultApp.swift#L27) for the 30-second background re-auth gate.
- **`\.colorScheme`** in design-system components when they need to adapt — currently rare because `FinColors` is monochrome (see [04-design-system.md](./04-design-system.md)).

## The decision rule

When deciding where a dependency goes, ask:

1. **Is it `@Observable` UI state?** → Environment if read by many views; otherwise `@State` at the screen owner.
2. **Is it a service the Domain or Data layer needs?** → `AppContainer`.
3. **Is it both?** → Environment-inject for views, parameter-inject for VMs. (Only `UserPreferences` qualifies in FinVault.)
4. **Is the consumer a ViewModel or use case?** → Never `@Environment`. Parameter-inject from the coordinator factory.

## Best practices observed

- **One owner of the lifetime, in `@State` at the App.** Environment receives the same instance.
- **Type-keyed environment, no custom `EnvironmentKey`** — the `.environment(observable)` form is sufficient for everything FinVault uses.
- **Services never reach views.** A view needing data calls a method on its VM; the VM holds the use case.
- **Two parallel injection paths for `UserPreferences`** are documented and intentional.

## Pitfalls

- **Service injection through `@Environment`.** Tempting and wrong: it forces SwiftUI imports into Domain types and breaks unit testability.
- **Multiple instances of an `@Observable` in the environment.** `.environment(coordinator)` followed by `.environment(otherCoordinator)` of the same type silently overrides. Always inject once at the top owner.
- **Environment value used outside a render context.** `@Environment` only resolves inside `body`. A `Task { }` capturing the wrapper won't see updates the way the view does — capture the resolved value or use the constructor-injected reference.
- **Mixing `EnvironmentObject` and `@Environment(_.self)`.** `EnvironmentObject` is the `ObservableObject`-era API. New code uses the type-keyed form.

## TODO

- None outstanding for environment wiring. Future addition (auth state machine?) should reuse the same shape.

## See also

- [01-observable-pattern.md](./01-observable-pattern.md) — `@Observable` and `@State` at the App.
- [01-Architecture/03-dependency-injection.md](../01-Architecture/03-dependency-injection.md) — `AppContainer` factories.
- [01-Architecture/02-mvvm-coordinator.md](../01-Architecture/02-mvvm-coordinator.md) — coordinator builds VMs.
