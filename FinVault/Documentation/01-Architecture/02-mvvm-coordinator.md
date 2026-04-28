---
status: stable
last-updated: 2026-04-27
covers: 848a2ce
---

# MVVM + Coordinator

> **TL;DR** — FinVault uses MVVM for screen state and a Coordinator hierarchy for navigation. Coordinators are `@Observable @MainActor final class` types that own a `Route` enum (path) and a `Sheet` enum (modals). ViewModels are `@Observable` types holding use-case protocols and exposing intent methods (`load()`, `submit()`, …). Views are pure functions of ViewModel state. The hierarchy is `AppCoordinator` → `RootTabCoordinator` → 5 per-tab coordinators (`HomeCoordinator`, `WealthCoordinator`, `TransactionsTabCoordinator`, `AccountsTabCoordinator`, `ProfileTabCoordinator`) plus the special `TransferCoordinator` presented as a sheet.

## Concept

**MVVM** (Model-View-ViewModel) splits a screen into three roles:

- **View** — declarative SwiftUI; reads state, fires intents.
- **ViewModel** — `@Observable` reference type holding screen state + a couple of injected use cases. Owns the loading/error/success state machine, never SwiftUI types.
- **Model** — Domain entities (`Account`, `Transaction`, …) plus the use cases the ViewModel calls.

**Coordinator** is a separate object that owns *navigation state*. It frees ViewModels from knowing which screen comes next. A coordinator typically holds:

- A `Route` enum (Hashable) used as the `NavigationStack` path.
- A `Sheet` enum (Identifiable + Hashable) for modals.
- Methods like `selectAccount(_:)`, `presentTransfer()` that mutate state and let SwiftUI re-render.

The two patterns compose: View → ViewModel (state) + Coordinator (navigation). ViewModels expose `onSelectAccount: (UUID) -> Void` closures injected by the coordinator, so a VM never imports `NavigationStack`.

## Why it matters

- **Testable VMs.** A ViewModel takes use-case protocols + closures. Tests instantiate it without a SwiftUI context, drive intents, assert state. No XCTest UI.
- **Navigation as data.** The path is `[Route]`, the sheet is `Sheet?`. Snapshot, restore, deep-link, and unit-test navigation by mutating values — no swizzling, no `UINavigationController` traversal.
- **No God-VM.** Coordinator owns navigation, VM owns screen state. Each stays small. A 500-line ViewModel is a smell that usually means routing is hidden inside it.
- **Re-auth + logout are trivial.** `AppCoordinator.requireUnlock(resumeTo:)` swaps `root` to `.unlock`. After unlock, it restores the previously-selected route. No screen knows.

## In FinVault

### The hierarchy

```
FinVaultApp                            (@main, App protocol)
    owns
AppCoordinator                         (@Observable @MainActor)
  • root: Route                        // splash | onboarding | auth | unlock | tabs | dashboard | accountDetail | settings
  • path: [Route]
  • sheet: Sheet?                      // .transfer
  • transferCoordinator: TransferCoordinator?
    creates
RootTabCoordinator                     (@Observable @MainActor)
  • selectedTab: TabID                 // home | wealth | transactions | accounts | profile
  • homeCoordinator         : HomeCoordinator
  • wealthCoordinator       : WealthCoordinator
  • transactionsCoordinator : TransactionsTabCoordinator
  • accountsCoordinator     : AccountsTabCoordinator
  • profileCoordinator      : ProfileTabCoordinator
```

Source: [`App/AppCoordinator.swift`](../../FinVault/FinVault/App/AppCoordinator.swift), [`Features/RootTab/RootTabCoordinator.swift`](../../FinVault/FinVault/Features/RootTab/RootTabCoordinator.swift).

### Coordinator anatomy (`AppCoordinator`)

[`App/AppCoordinator.swift:5-17`](../../FinVault/FinVault/App/AppCoordinator.swift#L5-L17):

```swift
@Observable
@MainActor
final class AppCoordinator {
    enum Route: Hashable {
        case splash
        case onboarding
        case auth
        case unlock
        case tabs
        case dashboard
        case accountDetail(accountID: UUID)
        case settings
    }
    enum Sheet: Identifiable, Hashable { case transfer; var id: Self { self } }
    var root: Route = .splash
    var path: [Route] = []
    var sheet: Sheet?
    ...
}
```

Note the four conventions:

1. **`@Observable @MainActor final class`** — Observation macro generates change tracking; `@MainActor` because it owns UI state; `final` because subclassing a coordinator is always a smell.
2. **Nested `Route` and `Sheet` enums** — kept inside the coordinator to scope names. Two `.settings` cases in two coordinators don't collide.
3. **`var root`, `var path`, `var sheet`** — three pieces of navigation state, all observable.
4. **VM caching** — `dashboardViewModelCache: DashboardViewModel?` etc. Each `ViewModel()` accessor returns the cached instance (idempotent). `invalidateSessionViewModels()` is called on logout.

### ViewModel anatomy

ViewModels are also `@Observable`. They take *closures* for navigation — never a coordinator reference. Example from [`AppCoordinator.dashboardViewModel()`](../../FinVault/FinVault/App/AppCoordinator.swift#L58-L68):

```swift
let vm = DashboardViewModel(
    useCase: container.makeLoadDashboardUseCase(),
    onSelectAccount: { [weak self] id in self?.selectAccount(id) },
    onOpenTransfer:  { [weak self] in self?.presentTransfer() },
    onOpenSettings:  { [weak self] in self?.openSettings() }
)
```

The VM emits intents through closures. The coordinator translates them into navigation state changes. Result: VM has no opinion on whether selection pushes a screen, presents a sheet, or switches a tab.

### Per-tab coordinator pattern

[`Features/RootTab/RootTabCoordinator.swift`](../../FinVault/FinVault/Features/RootTab/RootTabCoordinator.swift) creates five child coordinators in `init` and wires their callbacks (`onPayCardBill`, `onTransferFinished`, `onOpenWealth`, …). Cross-tab actions surface as method calls *on the parent*: `RootTabCoordinator.openAccountDetail(_:)` switches the tab and pushes on the destination's path.

This means: **no child coordinator reaches into another's `@Observable` state**. The parent is the only authoritative router across tabs.

## Best practices used

- **`@Observable` everywhere; no `ObservableObject`.** Confirm: `grep -r ObservableObject FinVault/FinVault` returns nothing.
- **Closures, not coordinator references, in VMs.** Keeps VMs free of coordinator types and breaks retain cycles.
- **`[weak self]` on every coordinator-capturing closure.** Coordinators own VMs; a strong VM→coordinator cycle would leak the entire navigation tree.
- **VM caching keyed by identity** (e.g. `accountDetailViewModelCache: [UUID: AccountDetailViewModel]`) so the same account screen doesn't lose state on pop+push.
- **Nested enums for routes/sheets** scope names per coordinator and keep types compiler-checkable.
- **Coordinator owns sub-coordinators directly** (`var transferCoordinator: TransferCoordinator?`) — no DI factory at runtime once a coordinator is alive.

## Pitfalls

- **Putting `NavigationLink` inside a ViewModel.** Forbidden by [`finvault-conventions`](../../../.claude/skills/finvault-conventions/SKILL.md). Navigation lives in coordinators.
- **A VM that depends on `AppCoordinator`.** Replace with closures. A VM that knows about its coordinator can never be unit-tested in isolation.
- **Forgetting to clear caches on logout.** `AppCoordinator.invalidateSessionViewModels()` + `rootTabCoordinatorCache = nil` are critical — otherwise a logged-out user's data lingers in memory.
- **Using `@StateObject` / `ObservableObject`.** Both are pre-iOS 17 idioms. Use `@State coordinator` + `@Bindable` + `@Environment(MyType.self)`.
- **Using `@Published`.** Same — pre-Observation. Mark properties `var` and let the macro do its thing.

## TODO (production gaps from this doc)

- Deep-link / universal-link router on `RootTabCoordinator` (P1) — currently only in-app deep-link enums (`AppNotification.DeepLink`, `Offer.DeepLink`) are wired; URL → route mapping not done.
- Persist `selectedTab` across launches optionally (P2) — Requirement open question, see `Requirement/01-architecture-delta.md` §"Open questions".
- Scene-state restoration (`SceneStorage` for `path`) (P2).

## See also

- [`03-dependency-injection.md`](./03-dependency-injection.md) — how `AppContainer` constructs the use cases coordinators consume.
- [`04-navigation.md`](./04-navigation.md) — `NavigationStack`-per-tab + sheet rules.
- [`04-SwiftUI/01-observable-pattern.md`](../04-SwiftUI/01-observable-pattern.md) — Observation macro semantics (Session 3).
- Apple — [Migrating from the Observable Object protocol to the Observable macro](https://developer.apple.com/documentation/swiftui/migrating-from-the-observable-object-protocol-to-the-observable-macro).
