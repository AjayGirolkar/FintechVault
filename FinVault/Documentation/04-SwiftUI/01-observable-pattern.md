---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# @Observable pattern

> **TL;DR** — FinVault uses Swift's Observation system (iOS 17+): `@Observable` on every coordinator and ViewModel, `@Bindable` for two-way binding inside views, `@Environment(AppCoordinator.self)` for global access, `@State` to *own* a reference type from the App entry point. There is no `ObservableObject` and no `@Published` anywhere in the Swift sources. The only `ObservableObject` references are inside `Features/Payment/PAYMENT_README.md`, which is documentation prose, not code.

## Concept

Pre-iOS-17 SwiftUI tracked changes via `ObservableObject` + `@Published` — every property had to be marked, and the observation graph re-rendered any view holding the object regardless of which property changed.

The `@Observable` macro replaces both:

- Decorate a class with `@Observable` and the macro generates per-property change tracking.
- Views using the object only re-render for properties they actually read. The framework records reads on each render pass.
- Properties need no per-property attribute. Plain `var` is observed.
- `@State` owns the object's lifetime (the view does not let it die between body invocations).
- `@Bindable` produces a `Binding` to a property of an `@Observable` type.
- `@Environment(_.self)` injects an `@Observable` into the environment for descendants.

## Why it matters

- **Free granular invalidation.** Reading `vm.state` in one view and `vm.someUnrelatedField` in another causes only the relevant view to redraw on a change.
- **No closure-publisher gymnastics.** No `@Published`, no Combine pipelines for state. View → Observable → View is direct.
- **Cleaner tests.** A test instantiates the VM and reads properties; nothing to subscribe to.
- **Plays with strict concurrency.** `@Observable @MainActor final class …` is the standard shape; the macro respects actor isolation.

## In FinVault

### App owns the lifetime via `@State`

```swift
@main
struct FinVaultApp: App {
    @State private var coordinator: AppCoordinator
    @State private var preferences: UserPreferences

    init() {
        let container = AppContainer()
        let preferences = UserPreferences()
        _preferences  = State(initialValue: preferences)
        _coordinator  = State(initialValue: AppCoordinator(container: container, preferences: preferences))
    }
    …
}
```

(See [`FinVaultApp.swift:1-23`](../../FinVault/FinVault/App/FinVaultApp.swift#L1-L23).) `@State` is what holds an `@Observable` reference type alive across body invocations. `_state = State(initialValue: …)` is the underscore-API way to seed `@State` from `init` — the regular `@State var x = …` form must be a literal at declaration time.

### Inject into the environment for descendants

```swift
WindowGroup {
    RootView()
        .environment(coordinator)
        .environment(preferences)
}
```

`.environment(_:)` (no key path) places an `@Observable` into the environment keyed by its type. Descendants read it back with `@Environment(AppCoordinator.self)`.

### Read with `@Environment`, mutate with `@Bindable`

```swift
private struct RootView: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.scenePhase) private var scenePhase
    @State private var backgroundedAt: Date?

    var body: some View {
        @Bindable var coordinator = coordinator
        Group {
            if coordinator.root == .tabs {
                RootTabView(coordinator: coordinator.rootTabCoordinator())
            } else {
                NavigationStack(path: $coordinator.path) { … }
            }
        }
    }
}
```

(See [`FinVaultApp.swift:25-68`](../../FinVault/FinVault/App/FinVaultApp.swift#L25-L68).) Three things to notice:

- `@Environment(AppCoordinator.self)` reads the coordinator without owning it.
- `@Bindable var coordinator = coordinator` shadows the immutable environment value with a `Bindable` wrapper, giving access to `$coordinator.path` etc.
- `$coordinator.path` produces a `Binding<[Route]>` for the `NavigationStack`'s path argument.

### ViewModel anatomy

```swift
@Observable
@MainActor
final class HomeTabViewModel {
    enum State: Equatable {
        case loading
        case loaded(HomeSnapshot)
        case error(VaultError)
    }
    private(set) var state: State = .loading
    …
}
```

(See [`HomeTabViewModel.swift`](../../FinVault/FinVault/Features/HomeTab/HomeTabViewModel.swift).) Plain `var state` — no `@Published`. `private(set)` enforces "view reads, intents write".

### `UserPreferences` — observable + persistence

```swift
@Observable
@MainActor
final class UserPreferences {
    var hideAmounts: Bool {
        didSet { UserDefaults.standard.set(hideAmounts, forKey: Keys.hideAmounts) }
    }
    …
}
```

(See [`UserPreferences.swift`](../../FinVault/FinVault/Shared/UserPreferences.swift).) `didSet` writes through to `UserDefaults`. The `@Observable` macro handles change-tracking; `didSet` handles persistence. The two compose without ceremony.

### Why `ObservableObject` is gone

- Per-property invalidation (was: full-object invalidation).
- No `@Published` clutter.
- No `objectWillChange` publisher to subscribe to from non-View contexts.
- Plays with `@MainActor` isolation more cleanly.

The greps in [HANDOFF.md](../HANDOFF.md) verify that no Swift source uses `ObservableObject` or `@Published`. The only matches are inside a Markdown README file, which is documentation prose for a third-party SDK integration and does not affect the build.

## Best practices observed

- **`@Observable` + `@MainActor` + `final class`** is the standard ViewModel/Coordinator shape.
- **`@State` only at the top-most owner.** Below that, prefer `@Environment` for globals and plain `let viewModel: VM` parameters for screen-scoped instances.
- **`private(set)`** on observed properties prevents accidental writes from views.
- **`@Bindable` for `Binding` projection** of `@Observable`. The shadow-rebinding (`@Bindable var x = x`) is the canonical idiom inside `body`.

## Pitfalls

- **Forgetting `@State` at the top owner.** A bare `let coordinator = AppCoordinator(...)` inside an `App` struct creates a fresh instance every body call. `@State` is what makes it persist.
- **Capturing `@Observable` in a `Task` without `await`.** Plain captures are fine; the value is reference-typed. But mutating a `@MainActor` observable from a non-main `Task` requires an `await` hop or `@MainActor` annotation on the closure.
- **Reading `@Observable` outside a SwiftUI render context.** Allowed, but no observation is recorded — useful for one-shot use, dangerous if you expected re-renders.
- **Mixing `ObservableObject` and `@Observable`.** Don't. Pick one per type. New code should be `@Observable`.

## TODO

- Audit `Features/Payment/PAYMENT_README.md` to remove the `ObservableObject` / `@Published` references; the actual code uses `@Observable`. Doc drift, low priority.

## See also

- [02-navigation-stack.md](./02-navigation-stack.md) — `@Bindable var coordinator` + `$coordinator.path`.
- [03-environment-injection.md](./03-environment-injection.md) — what belongs in `.environment(...)` and what does not.
- [01-Architecture/02-mvvm-coordinator.md](../01-Architecture/02-mvvm-coordinator.md) — VM/coordinator anatomy.
