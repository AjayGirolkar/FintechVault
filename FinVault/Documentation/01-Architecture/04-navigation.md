---
status: stable
last-updated: 2026-04-27
covers: 848a2ce
---

# Navigation

> **TL;DR** — FinVault uses one `NavigationStack(path:)` per scope, never a global one. `AppCoordinator` owns the pre-tab stack (splash/onboarding/auth/unlock); each tab coordinator owns its own `path: [Route]` post-unlock. Modal sheets are scoped to the coordinator that presents them — `AppCoordinator.sheet = .transfer` for the flagship transfer flow, never to a tab. Cross-tab routing flows through `RootTabCoordinator`. The scene-phase observer in `RootView` enforces a 30-second background-to-unlock policy.

## Concept

iOS 16 introduced `NavigationStack(path:)`. The path is data — a `Hashable` collection — so navigation is observable, snapshot-able and unit-testable. The pattern in FinVault:

1. Each coordinator declares a nested `enum Route: Hashable` describing every destination it can reach.
2. The coordinator stores `var path: [Route] = []`.
3. The view uses `NavigationStack(path: $coordinator.path) { ... .navigationDestination(for: Route.self) { ... } }`.
4. Sheets use `enum Sheet: Identifiable, Hashable` and `.sheet(item: $coordinator.sheet)`.

Combined with the Coordinator pattern (see [`02-mvvm-coordinator.md`](./02-mvvm-coordinator.md)), navigation becomes a value-type state mutation — no `UINavigationController`, no swizzling, no fragile push-pop animation timing.

## Why it matters

- **Snapshotable navigation.** `print(coordinator.path)` is the entire navigation state.
- **Deep links are pure data.** Decoding a URL into `[HomeRoute]` and assigning it is the entire deep-link engine.
- **Re-auth is trivial.** Reset `path` to `[]`, swap `root` to `.unlock`, restore on success.
- **One stack per tab preserves user context.** Switching tabs and back leaves each tab's path intact (a global stack would lose this).
- **Sheets scope cleanly.** A modal presented by the Transactions tab can't accidentally outlive a tab switch.

## In FinVault

### Pre-tab navigation: `AppCoordinator`

[`App/FinVaultApp.swift:30-43`](../../FinVault/FinVault/App/FinVaultApp.swift#L30-L43):

```swift
Group {
    if coordinator.root == .tabs {
        RootTabView(coordinator: coordinator.rootTabCoordinator())
    } else {
        NavigationStack(path: $coordinator.path) {
            rootView(for: coordinator.root)
                .navigationDestination(for: AppCoordinator.Route.self) { route in
                    destinationView(for: route)
                }
        }
    }
}
```

Until unlock, the app is a single `NavigationStack` over `AppCoordinator.Route`. After unlock (`root == .tabs`), we hand over to `RootTabView` which contains five independent stacks.

### Tab-time navigation: `RootTabView`

[`Features/RootTab/RootTabView.swift:5-35`](../../FinVault/FinVault/Features/RootTab/RootTabView.swift#L5-L35):

```swift
TabView(selection: $coordinator.selectedTab) {
    NavigationStack(path: $coordinator.homeCoordinator.path) {
        coordinator.homeCoordinator.rootView()
    }
    .tabItem { Label("Home", systemImage: "house") }
    .tag(TabID.home)
    // … same shape for wealth, transactions, accounts, profile
}
```

Each tab's `NavigationStack` binds a *different* `path` owned by *its own* coordinator. Tab switches don't reset paths.

### Sheets

`AppCoordinator.Sheet` has one case today — `.transfer`. Presented at the app level because the legacy transfer flow predates the tab restructure. Today's pattern would attach it to `TransactionsTabCoordinator`, but reusing the existing flagship coordinator is fine and called out in [`Requirement/01-architecture-delta.md`](../../../Requirement/01-architecture-delta.md) §"What stays exactly the same".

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

`.interactiveDismissDisabled()` prevents accidentally swiping away a multi-step financial flow.

### Cross-tab routing

`RootTabCoordinator` is the only place where one tab's action lands in another. Pattern from [`Features/RootTab/RootTabCoordinator.swift:53-71`](../../FinVault/FinVault/Features/RootTab/RootTabCoordinator.swift#L53-L71):

```swift
func openAccountDetail(_ id: UUID) {
    selectedTab = .accounts
    accountsCoordinator.openAccountDetail(id: id)
}

func openQuickAction(_ action: HomeTabViewModel.QuickAction) {
    selectedTab = .transactions
    transactionsCoordinator.openFromHomeQuickAction(action)
}
```

A child coordinator never reaches into another child. Child → parent (`onPayCardBill`, `onTransferFinished`) bubbles up; parent → child dispatches down. Strict.

### In-app deep links

[`Features/RootTab/RootTabCoordinator.swift:73-99`](../../FinVault/FinVault/Features/RootTab/RootTabCoordinator.swift#L73-L99) handles two deep-link enums (`AppNotification.DeepLink`, `Offer.DeepLink`). Both are exhaustive switches that map to a tab. URL-based universal links → tabs are not yet wired (P1 in `ROADMAP.md`).

### Scene-phase re-auth gate

[`App/FinVaultApp.swift:44-58`](../../FinVault/FinVault/App/FinVaultApp.swift#L44-L58):

```swift
.onChange(of: scenePhase) { _, newValue in
    switch newValue {
    case .background:
        backgroundedAt = Date()
    case .active:
        guard let backgroundedAt else { return }
        let seconds = Date().timeIntervalSince(backgroundedAt)
        if seconds >= 30, coordinator.root == .tabs {
            coordinator.requireUnlock(resumeTo: .tabs)
        }
        self.backgroundedAt = nil
    default: break
    }
}
```

Backgrounding ≥ 30 s while in `.tabs` forces an unlock prompt; on success, `AppCoordinator` restores `root = .tabs`. Per-tab paths are intentionally preserved; per `Requirement/01-architecture-delta.md` §"Foreground re-auth policy" tab paths could optionally reset, currently they don't.

## Navigation rules (summarised from convention)

1. **One `NavigationStack` per tab**, not a global stack.
2. **Sheets are scoped** to the presenting coordinator.
3. **Cross-tab moves go through `RootTabCoordinator`** as a method call.
4. **Re-auth resets `root`, optionally resets per-tab paths.**
5. **No `NavigationLink`** for app navigation — use `coordinator.push(_:)`. (`NavigationLink` is fine for value-only static navigation rare in this app.)
6. **No `NavigationPath` / SwiftUI navigation types in ViewModels** — paths live in coordinators.

## Best practices used

- **Routes & Sheets are nested enums** so two coordinators can each have a `.detail(UUID)` without name collision.
- **Routes are `Hashable`**, sheets are `Identifiable + Hashable` (SwiftUI requires `Identifiable` for `.sheet(item:)`).
- **Deep-link enums are exhaustive switches** — adding a new case forces a compiler error in every router.
- **`@Bindable var coordinator`** in views — required to bind `$coordinator.path`.
- **`accessibilityIdentifier("rootTab.view")`** on `RootTabView` — first hint of accessibility instrumentation; pattern should expand (P1).

## Pitfalls

- **Pushing to a tab's stack while it's not selected.** Cosmetic bug — user sees the push only after switching tabs. Always `selectedTab = .x` *before* you `push`.
- **Presenting a sheet at the app level when it logically belongs to a tab.** Today's `.transfer` sheet is the one exception, deliberate. New sheets should attach to their tab coordinator.
- **Forgetting `@MainActor` on the coordinator.** Mutating `path` off the main actor is a SwiftUI assertion in DEBUG and a race in RELEASE.
- **Storing `NavigationLink` values** in path — they aren't `Hashable`. Always use the `Route` enum.

## TODO (production gaps from this doc)

- Universal-link → `[Route]` decoder (P1). `finvault://` scheme is mentioned in [`Requirement/01-architecture-delta.md`](../../../Requirement/01-architecture-delta.md) but not implemented.
- `SceneStorage` for `path` persistence across cold launches (P2).
- Decide and implement: should re-auth reset per-tab paths? Currently it doesn't (P2).
- Hide tab bar inside modal payment flows — currently natural since sheet covers tab bar (P2 only if it ever doesn't).

## See also

- [`02-mvvm-coordinator.md`](./02-mvvm-coordinator.md) — coordinator anatomy.
- [`04-SwiftUI/02-navigation-stack.md`](../04-SwiftUI/02-navigation-stack.md) — Apple-API-level details (Session 3).
- [`Requirement/01-architecture-delta.md`](../../../Requirement/01-architecture-delta.md) §"Navigation rules".
- Apple — [Migrating to NavigationStack](https://developer.apple.com/documentation/swiftui/migrating-to-new-navigation-types).
