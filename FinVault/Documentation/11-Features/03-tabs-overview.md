---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Tabs — Root Navigation Overview

> **TL;DR** — `RootTabView` hosts a `TabView` with **5 tabs**: Home, Wealth, Transactions, Accounts, Profile. Each tab owns a `NavigationStack` backed by a dedicated coordinator. `RootTabCoordinator` holds all five child coordinators and the selected-tab state. Payment and Transfer are not tabs — they appear as sheets presented from within tabs.

## Tab definition

```swift
// Features/RootTab/TabID.swift
enum TabID: Hashable {
    case home
    case wealth
    case transactions
    case accounts
    case profile
}
```

## `RootTabView`

```swift
TabView(selection: $coordinator.selectedTab) {
    NavigationStack(path: $coordinator.homeCoordinator.path)   { ... } .tag(.home)
    NavigationStack(path: $coordinator.wealthCoordinator.path) { ... } .tag(.wealth)
    TransactionsTabView(coordinator: coordinator.transactionsCoordinator)   .tag(.transactions)
    NavigationStack(path: $coordinator.accountsCoordinator.path){ ... } .tag(.accounts)
    ProfileTabView(coordinator: coordinator.profileCoordinator)            .tag(.profile)
}
.accessibilityIdentifier("rootTab.view")
```

Each tab binds `path` to its coordinator — tap-back clears the stack, deep-link can push routes programmatically.

## Tab inventory

| Tab | Icon | Root view | Coordinator | Key sub-views |
|---|---|---|---|---|
| **Home** | `house` | `HomeTabView` | `HomeCoordinator` | Dashboard snapshot, notifications list |
| **Wealth** | `chart.pie` | Wealth root | `WealthCoordinator` | Portfolio, goals, SIPs |
| **Transactions** | `arrow.left.arrow.right` | `TransactionsTabView` | `TransactionsCoordinator` | Transaction list, filters |
| **Accounts** | `creditcard` | `AccountsTabView` | `AccountsTabCoordinator` | Account detail, cards, mandates, bills, statements |
| **Profile** | `person.crop.circle` | `ProfileTabView` | `ProfileCoordinator` | Settings, personal info |

## `RootTabCoordinator`

`@Observable @MainActor final class RootTabCoordinator`

Holds:
- `selectedTab: TabID` — tab selection binding.
- `homeCoordinator: HomeCoordinator`
- `wealthCoordinator: WealthCoordinator`
- `transactionsCoordinator: TransactionsTabCoordinator`
- `accountsCoordinator: AccountsTabCoordinator`
- `profileCoordinator: ProfileCoordinator`

Each child coordinator is created in `RootTabCoordinator.init(container:preferences:onLogout:)`.

## Per-tab coordinator pattern

All tab coordinators follow the same pattern:

```swift
@Observable @MainActor final class HomeCoordinator {
    var path: [HomeRoute] = []
    let container: AppContainer

    func rootView() -> some View { HomeTabView(coordinator: self) }
    func navigateTo(_ route: HomeRoute) { path.append(route) }
}
```

`HomeRoute` (and equivalent per-tab `*Route` enums) are `Hashable` value types used as `navigationDestination(for:)` keys.

## Sheets presented from tabs

Payment and Transfer are not tabs. They appear as sheets:

- **Transfer sheet** — triggered from Home or other tabs; presents `TransferContainerView` which owns `TransferCoordinator` (4-step internal NavigationStack).
- **Payment sheet** — `PaymentTabView` / `FinPaymentView` presented as a sheet from transaction/account entry points.

This keeps the tab bar visible after dismissal, maintaining user context.

## Gaps

### 1. No deep-link router

`RootTabCoordinator` has no `open(url:)` or `navigate(to:route:)` entry point. The `finvault://` scheme is spec'd in `Requirement/01-architecture-delta.md` but not implemented. Deep links land nowhere.

### 2. No tab-switch badge / notification count

`HomeCoordinator` fetches notifications (`NotificationsListViewModel`) but the tab badge (`tabItem { ... }.badge(count)`) is not wired.

### 3. `selectedTab` not persisted

Cold-launch always opens `.home`. If the user was on `.accounts` before backgrounding, they return to Home. Decision from `Requirement/01-architecture-delta.md` is open.

### 4. Only one `accessibilityIdentifier` on entire tab bar

`"rootTab.view"` exists. No per-tab identifiers for UI test targeting.

## TODO

- [ ] Implement `RootTabCoordinator.open(url: URL)` handling `finvault://` scheme (see ROADMAP #16).
- [ ] Wire notification-count badge: `homeCoordinator.unreadCount` → `.badge(count)` on Home tab item.
- [ ] Add `@SceneStorage("selectedTab")` or `UserPreferences.lastTab` for tab persistence (see ROADMAP #25).
- [ ] Add per-tab `accessibilityIdentifier` for UI tests.

## See also

- [01-Architecture/04-navigation.md](../01-Architecture/04-navigation.md) — coordinator + NavigationStack pattern.
- [01-Architecture/02-mvvm-coordinator.md](../01-Architecture/02-mvvm-coordinator.md) — coordinator anatomy.
- [11-Features/04-transfer-flow.md](./04-transfer-flow.md) — Transfer sheet presented from Home.
