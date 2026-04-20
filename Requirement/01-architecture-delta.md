---
doc: 01-architecture-delta
status: draft
owner: engineering
last-updated: 2026-04-20
---

# 01 — Architecture Delta

## Goal

Extend the current single-flow architecture to a five-tab super-app **without violating any convention** in [finvault-conventions](../.claude/skills/finvault-conventions/SKILL.md) and **without regressing** the existing flagship transfer flow.

## Current architecture (for reference)

```
┌──────────────────┐
│  FinVaultApp     │   @main
│  (App entry)     │
└────────┬─────────┘
         │ owns
         ▼
┌──────────────────┐
│  AppCoordinator  │   @Observable @MainActor
│  Route + path +  │   root = .splash | .onboarding | .unlock | .dashboard
│  sheet           │   sheet = .transfer?
└────────┬─────────┘
         │ uses
         ▼
┌──────────────────┐
│  AppContainer    │   Lazy DI, protocol-only surface
└──────────────────┘
```

Post-unlock today: `root = .dashboard` → dashboard is the root screen; account detail + settings pushed via `NavigationStack` path; transfer presented as a sheet via `TransferCoordinator`.

## Target architecture

```
┌──────────────────┐
│  FinVaultApp     │
└────────┬─────────┘
         ▼
┌──────────────────┐
│  AppCoordinator  │   Route = .splash | .onboarding | .unlock | .tabs
│                  │   After unlock ─▶ .tabs (hands off to RootTabCoordinator)
└────────┬─────────┘
         ▼
┌──────────────────────────────────────────────────────────────────┐
│  RootTabCoordinator                                              │
│  selectedTab: TabID                                              │
│  home / wealth / transactions / accounts / profile  (child coords)│
└─┬──────┬──────┬──────┬──────┬────────────────────────────────────┘
  │      │      │      │      │
  ▼      ▼      ▼      ▼      ▼
 Home   Wealth  Trans  Accts  Profile   ← each is its own Coordinator
 Coord  Coord   Coord  Coord  Coord        owning its own NavigationStack
                                            + Route enum + Sheet enum
```

Each tab coordinator is **peer** to the existing `TransferCoordinator` — same pattern, same lifecycle rules.

## Responsibilities

### `AppCoordinator` (touched, not rewritten)
- Still owns splash / onboarding / unlock routing.
- New post-unlock transition: instead of `root = .dashboard`, it becomes `root = .tabs` and instantiates `RootTabCoordinator`.
- Retains logout handling (re-enters unlock, discards `RootTabCoordinator`).
- Retains foreground re-auth policy (see [03-security-and-compliance.md](03-security-and-compliance.md)).

### `RootTabCoordinator` (new)
- `@Observable @MainActor final class`.
- Owns five child coordinators; instantiates them via `AppContainer`.
- Owns `selectedTab: TabID` enum.
- Owns deep-link dispatcher (routes `finvault://` URLs to the right child coordinator — stretch; not required for MVP).
- Does **not** own any screens directly; only routing.

### Per-tab coordinator (`HomeCoordinator`, `WealthCoordinator`, `TransactionsCoordinator`, `AccountsCoordinator`, `ProfileCoordinator`)
- `@Observable @MainActor final class`.
- Owns its own `path: [<Tab>Route]` and `sheet: <Tab>Sheet?`.
- Each has a root view + navigation destinations + modal sheets scoped to that tab.
- Receives dependencies via constructor injection from `RootTabCoordinator`, which in turn gets them from `AppContainer`.

## Tab routing model

Each tab coordinator defines its own route + sheet enum. Example for Transactions:

```swift
enum TransactionsRoute: Hashable {
    case root
    case sendMoney
    case billsHome
    case billDetail(billerID: UUID)
    case rechargeHome
    case rechargeDetail(operatorID: UUID)
    case travelHome
    case travelSearch(kind: TravelKind)
    case historyAll
    case transactionDetail(transactionID: UUID)
}

enum TransactionsSheet: Identifiable, Hashable {
    case qrScanner
    case transfer           // existing flagship — reused, not rewritten
    case requestMoney
    case billPaymentFlow(billerID: UUID)
    case rechargeCheckout(planID: UUID)
    case bookingConfirmation(bookingID: UUID)
    var id: Self { self }
}
```

Same shape applies to every other tab — see each tab doc for its enum.

## Root view composition

```swift
// RootTabView.swift (new)
struct RootTabView: View {
    @Bindable var coordinator: RootTabCoordinator

    var body: some View {
        TabView(selection: $coordinator.selectedTab) {
            HomeTabView(coordinator: coordinator.home)
                .tabItem { Label("Home", systemImage: "house.fill") }
                .tag(TabID.home)

            WealthTabView(coordinator: coordinator.wealth)
                .tabItem { Label("Wealth", systemImage: "chart.line.uptrend.xyaxis") }
                .tag(TabID.wealth)

            TransactionsTabView(coordinator: coordinator.transactions)
                .tabItem { Label("Pay", systemImage: "arrow.left.arrow.right.circle.fill") }
                .tag(TabID.transactions)

            AccountsTabView(coordinator: coordinator.accounts)
                .tabItem { Label("Accounts", systemImage: "creditcard.fill") }
                .tag(TabID.accounts)

            ProfileTabView(coordinator: coordinator.profile)
                .tabItem { Label("Profile", systemImage: "person.crop.circle.fill") }
                .tag(TabID.profile)
        }
    }
}
```

Each `<Tab>TabView` wraps its own `NavigationStack(path:)` bound to its coordinator's path.

## `AppContainer` extension pattern

New factory methods added — **no breaking changes** to existing ones:

```swift
// AppContainer additions (sketch)
extension AppContainer {
    // Repositories
    var upiAccountsRepository: any UPIAccountsRepositorying { ... }
    var billersRepository: any BillersRepositorying { ... }
    var operatorsRepository: any OperatorsRepositorying { ... }
    var portfolioRepository: any PortfolioRepositorying { ... }
    var holdingsRepository: any HoldingsRepositorying { ... }
    var goalsRepository: any GoalsRepositorying { ... }
    var cardsRepository: any CardsRepositorying { ... }
    var mandatesRepository: any MandatesRepositorying { ... }
    var userProfileRepository: any UserProfileRepositorying { ... }
    var beneficiariesRepository: any BeneficiariesRepositorying { ... }
    var travelRepository: any TravelRepositorying { ... }
    var notificationsRepository: any NotificationsRepositorying { ... }

    // Use cases
    func makePayViaUPIUseCase() -> any PayViaUPIUseCasing { ... }
    func makePayBillUseCase() -> any PayBillUseCasing { ... }
    func makeRechargeUseCase() -> any RechargeUseCasing { ... }
    func makeSearchTrainsUseCase() -> any SearchTrainsUseCasing { ... }
    func makeSearchFlightsUseCase() -> any SearchFlightsUseCasing { ... }
    func makeLoadPortfolioUseCase() -> any LoadPortfolioUseCasing { ... }
    func makeLoadHoldingDetailUseCase() -> any LoadHoldingDetailUseCasing { ... }
    func makeLinkAssetUseCase() -> any LinkAssetUseCasing { ... }
    func makeLoadAccountsOverviewUseCase() -> any LoadAccountsOverviewUseCasing { ... }
    func makeLoadCardDetailUseCase() -> any LoadCardDetailUseCasing { ... }
    func makeUpdateProfileUseCase() -> any UpdateProfileUseCasing { ... }
    func makeManageBeneficiariesUseCase() -> any ManageBeneficiariesUseCasing { ... }

    // Coordinators
    func makeRootTabCoordinator() -> RootTabCoordinator { ... }
    func makeHomeCoordinator() -> HomeCoordinator { ... }
    func makeWealthCoordinator() -> WealthCoordinator { ... }
    func makeTransactionsCoordinator() -> TransactionsCoordinator { ... }
    func makeAccountsCoordinator() -> AccountsCoordinator { ... }
    func makeProfileCoordinator() -> ProfileCoordinator { ... }
}
```

All lazy-resolved, all launch-arg–aware (same as today's `useRemoteRepo`, `fakeBiometricSuccess`, etc.).

## Folder layout changes

```
FinVault/FinVault/
├── App/
│   ├── FinVaultApp.swift                    (touched — root view swap)
│   ├── AppCoordinator.swift                 (touched — add .tabs route)
│   └── RootTabCoordinator.swift             (new)
├── DI/
│   └── AppContainer.swift                   (touched — new factories)
├── Domain/
│   ├── Entities/                            (new files — see 04-data-model.md)
│   ├── Repositories/                        (new protocols)
│   └── UseCases/                            (new use cases)
├── Data/
│   ├── Repositories/                        (new Mock impls)
│   ├── Fixtures/
│   │   ├── DemoSeed.swift                   (existing)
│   │   ├── BillersFixture.json              (new)
│   │   ├── OperatorsFixture.json            (new)
│   │   ├── PortfolioFixture.json            (new)
│   │   ├── CardsFixture.json                (new)
│   │   └── TravelFixture.json               (new)
│   └── Security/                            (unchanged — reused as-is)
├── Presentation/
│   ├── Common/                              (unchanged — reused)
│   ├── Splash/ Onboarding/ Unlock/          (unchanged)
│   ├── Dashboard/                           (kept — reused inside Home tab)
│   ├── AccountDetail/                       (kept — reused inside Accounts tab)
│   ├── Transfer/                            (kept — reused inside Transactions tab)
│   ├── Settings/                            (kept — folded into Profile tab)
│   ├── RootTab/                             (new — RootTabView + TabID)
│   ├── HomeTab/                             (new folder — views + VMs)
│   ├── WealthTab/                           (new folder — views + VMs)
│   ├── TransactionsTab/                     (new folder — views + VMs)
│   ├── AccountsTab/                         (new folder — views + VMs)
│   └── ProfileTab/                          (new folder — views + VMs)
└── Shared/                                  (unchanged — Logger, Money, Haptics)
```

**Nothing is deleted.** Existing folders stay; new ones are added. `DashboardView`, `AccountDetailView`, `TransferCoordinator`, `SettingsView` are consumed from their new tab hosts.

## Dependency rule (reaffirmed)

Unchanged from the convention:

```
Presentation (SwiftUI / VMs / Coordinators)
      │
      ▼
Domain (entities / repository protocols / use cases)       ← Presentation imports only this
      ▲
      │
Data (concrete repositories / networking / security / fixtures)
```

**Cross-tab communication** happens only through Domain. Example: a Home-tab "Pay" button deep-links to the Transactions tab by calling `RootTabCoordinator.openTransactions(.sendMoney(prefilled:))`. The Home coordinator does **not** reach into the Transactions coordinator's state directly.

## Navigation rules

1. **One `NavigationStack` per tab** (not a global stack). Tab switches preserve in-stack state.
2. **Modal sheets are tab-scoped**, never root-scoped (so dismissing one doesn't surprise another tab).
3. **Deep link between tabs** goes through `RootTabCoordinator.switchTo(.transactions, route: .sendMoney)`; the destination tab coordinator decides how to land on that route.
4. **Re-auth** (backgrounding > 30s, biometric prompt on resume) resets tab paths to root to prevent surprising the user with mid-flow state after a lock.

## Logout flow

`ProfileCoordinator.logoutRequested()` → bubbles to `RootTabCoordinator.logoutRequested()` → bubbles to `AppCoordinator.logoutRequested()` → clears Keychain session, discards `RootTabCoordinator`, sets `root = .unlock`.

## Foreground re-auth policy

Unchanged from today's `AppCoordinator.applicationWillEnterForeground`. If > 30s elapsed since last active, re-show Unlock. After success, `AppCoordinator` returns to `.tabs` and restores the previously-selected tab (but resets per-tab paths to root).

## What stays exactly the same

| Component | Status |
|---|---|
| `KeychainService` | unchanged, reused by all new flows |
| `BiometricAuthenticator` | unchanged, reused for every sensitive op |
| `CryptoService` | unchanged; new persisted records use `seal/open` via `SecureStoreActor` |
| `AppAttestService` | unchanged; new sensitive ops call `assertion(for:)` |
| `CertificatePinningValidator` + `PinnedURLSessionDelegate` | unchanged |
| `TransferCoordinator` + all 4 transfer views + `SubmitTransferUseCase` + `OTPUseCase` | unchanged — hosted by `TransactionsCoordinator` instead of `AppCoordinator` |
| `SettingsView` | unchanged — embedded inside Profile tab's Settings → Security subsection |
| `DashboardView` | unchanged — embedded inside Home tab's hero section |
| `AccountDetailView` | unchanged — pushed from Accounts tab |
| `VaultError` | extended with new nested failure enums (additive only) |
| `AuditEvent.Kind` | extended with new cases (additive only) |
| Logger subsystems | `app / security / network / data / ui` retained; no new subsystem needed |

## What must NOT happen

- ❌ No `@EnvironmentObject` / `ObservableObject` introduced.
- ❌ No singletons.
- ❌ No coordinator reaches into another coordinator's `@Observable` state.
- ❌ No SwiftUI navigation types (`NavigationLink`, `NavigationPath`) inside ViewModels — navigation remains coordinator-driven via injected closures or coordinator methods.
- ❌ No direct Data-layer imports from Presentation.
- ❌ No third-party dependencies (SwiftLint remains the only dev-time exception).

## Incremental adoption plan

The architecture delta ships in **Phase 0** of the roadmap — before any tab gets its features. After Phase 0:

- The app renders a tab bar with 5 tabs.
- Home tab shows the existing `DashboardView` verbatim.
- Transactions tab shows a placeholder "Coming soon" state but can already launch the existing transfer sheet.
- Accounts tab pushes to the existing `AccountDetailView`.
- Profile tab shows the existing `SettingsView` under Settings → Security.
- Wealth tab shows empty state.

This lets us merge the restructuring without regressing the flagship flow, and then build each tab's features in subsequent phases. See [99-roadmap.md](99-roadmap.md).

## Open questions

1. Should tab state persist across launches (e.g. always land on last-used tab)? (Default: always land on Home after unlock; stretch: remember last tab.)
2. Should the tab bar hide when inside a modal payment flow? (Default: yes — sheet covers it naturally; no extra code needed.)
3. Keep `AppCoordinator` owning the root `NavigationStack` even after `.tabs` (for pre-unlock flows only), or let each tab coordinate its own stack exclusively post-unlock? (Default: the latter — `AppCoordinator` stops managing a stack once `.tabs` is active.)
