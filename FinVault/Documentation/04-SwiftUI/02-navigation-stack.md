---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# NavigationStack mechanics

> **TL;DR** — Navigation in FinVault is data: a `Route` enum array drives a `NavigationStack(path:)`, a `Sheet?` enum drives `.sheet(item:)`. Coordinators own those values; views render them via `navigationDestination(for:)`. There is no segue, no `UINavigationController`, no programmatic `push`. This doc covers the SwiftUI API mechanics; for the FinVault application of the pattern (per-tab stacks, scene-phase re-auth gate), see [`01-Architecture/04-navigation.md`](../01-Architecture/04-navigation.md).

## Concept

iOS 16+ `NavigationStack` exposes navigation as state:

- `NavigationStack(path: Binding<[Route]>) { rootView }` — the path binding is the source of truth.
- `.navigationDestination(for: Route.self) { route in destination(for: route) }` — register a destination builder for any value of type `Route`.
- Append a `Route` to the path → SwiftUI pushes. Pop the path → SwiftUI pops. Set the path to `[]` → pop to root. Set the path to `[a, b, c]` → multi-screen restoration in one assignment.
- `.navigationDestination(item: Binding<X?>)` (iOS 17+) for an optional binding form.
- `.sheet(item: Binding<S?>)` for modals where `S: Identifiable`.
- `.sheet(isPresented:)` for boolean modals.

The `Route` type must be `Hashable`. The `Sheet` type must be `Identifiable`.

## Why it matters

- **Deep links.** A push notification sets `path = [.accountDetail(id), .statement(month)]` and the screen restores fully.
- **State restoration.** The path is encodable; the system can persist and resume.
- **Testable.** A unit test mutates the path and asserts the resulting routes — no UI traversal required.
- **Orthogonal to scene phase.** Scene re-auth (background → foreground) can swap the *root* without losing the per-stack path inside a tab.

## In FinVault

### One-stack-per-tab

`NavigationStack(path:)` appears in two places:

1. The **root** stack inside [`FinVaultApp.swift:36-41`](../../FinVault/FinVault/App/FinVaultApp.swift#L36-L41) — used only for non-tab routes (splash, onboarding, auth, unlock). When `coordinator.root == .tabs`, this branch is replaced by `RootTabView`.
2. **Each tab** owns its own `NavigationStack` keyed off its coordinator's path. (Detailed in [`01-Architecture/04-navigation.md`](../01-Architecture/04-navigation.md).)

This means a deep stack inside the Wealth tab is preserved when the user switches to Profile and back. The system does not collapse it.

### `Route` enum

```swift
enum Route: Hashable {
    case splash
    case onboarding
    case auth
    case unlock
    case tabs
    case dashboard
    case accountDetail(UUID)
    case settings
}
```

Each per-tab coordinator declares its own `Route` enum (e.g. `WealthCoordinator.Route`, `AccountsTabCoordinator.Route`). Different coordinators can have routes with the same name (`detail`) without collision because they are different types.

### Wiring up

```swift
NavigationStack(path: $coordinator.path) {
    rootView(for: coordinator.root)
        .navigationDestination(for: AppCoordinator.Route.self) { route in
            destinationView(for: route)
        }
}
```

Three pieces: the `path` binding (read/write through `@Bindable`), a root content view, and a `navigationDestination(for:)` registration that dispatches on the route value.

### `.sheet(item:)` for modals

```swift
.sheet(item: $coordinator.sheet) { sheet in
    switch sheet {
    case .transfer:
        if let transferCoordinator = coordinator.transferCoordinator {
            TransferContainerView(coordinator: transferCoordinator)
                .interactiveDismissDisabled()
        }
    }
}
```

(See [`FinVaultApp.swift:59-67`](../../FinVault/FinVault/App/FinVaultApp.swift#L59-L67).) The `Sheet` enum is `Identifiable + Hashable`. Setting `coordinator.sheet = .transfer` presents; setting it to `nil` dismisses. `.interactiveDismissDisabled()` blocks swipe-down on the transfer flow because dismissal mid-OTP would leak intent state.

### Pushing a route

Coordinators expose intent methods:

```swift
func selectAccount(_ id: UUID) {
    path.append(.accountDetail(id))
}

func popToRoot() {
    path.removeAll()
}
```

ViewModels call these via injected closures (`onTapAccount: (UUID) -> Void`), so VMs do not import `Route`.

### `navigationDestination(for:)` and the dispatch table

```swift
@ViewBuilder
private func destinationView(for route: AppCoordinator.Route) -> some View {
    rootView(for: route)
}
```

In FinVault the destination builder is the same function used for the root view — every route can render at the root or as a destination. Per-tab coordinators do the same.

### `@Bindable` is what makes `$coordinator.path` work

`AppCoordinator` is `@Observable`, which has no `Binding` projection by default. Inside `body`, `@Bindable var coordinator = coordinator` rewraps the environment value so `$coordinator.path` and `$coordinator.sheet` resolve. (See [`FinVaultApp.swift:31`](../../FinVault/FinVault/App/FinVaultApp.swift#L31).)

## Best practices observed

- **Path = `[Route]`. Sheet = `Sheet?`.** No third state machine for "current screen".
- **Hashable enum cases with associated values** carry the screen's input parameters.
- **`@ViewBuilder` dispatch table.** One switch from `Route` to view; no `if/else` ladders inside views.
- **`.interactiveDismissDisabled()` on stateful sheets** (transfer, OTP) so a swipe doesn't lose mid-flow state.

## Pitfalls

- **Mixing `NavigationLink(value:)` with imperative `path.append`.** Pick one entry point per destination. FinVault uses imperative pushes from coordinators because it makes deep links symmetric with user-driven pushes.
- **Routes that capture non-Hashable values.** `case foo(SomeClass)` will not compile; wrap reference types in IDs.
- **Sheet enums that are not `Identifiable`.** `.sheet(item:)` requires `Identifiable`. Use `id: Self { … }` returning a stable hash, or add an `id: UUID` associated value.
- **Restoring a path with stale `UUID`s.** A deep-link path that references a deleted account will land on a "not found" screen — handle in the destination builder, not by filtering the path.

## TODO

- Add a snapshot test that mutates `coordinator.path = [.dashboard, .accountDetail(id), .settings]` and verifies the rendered hierarchy.
- See ROADMAP for state-restoration encoding (currently absent).

## See also

- [01-Architecture/04-navigation.md](../01-Architecture/04-navigation.md) — FinVault's per-tab navigation, scene-phase re-auth gate.
- [01-observable-pattern.md](./01-observable-pattern.md) — `@Bindable` for `Binding` projection.
- [03-environment-injection.md](./03-environment-injection.md) — how the coordinator reaches descendant views.
