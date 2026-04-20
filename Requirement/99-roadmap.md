---
doc: 99-roadmap
status: draft
owner: engineering + product
last-updated: 2026-04-20
---

# 99 — Implementation Roadmap

> Ordered phases for turning the approved requirement docs into shipping code. Each phase is independently mergeable, keeps the flagship transfer flow green, and leaves the app in a demoable state.

## Guiding rules

1. **Flagship transfer must pass XCUITest at every phase boundary.** If it breaks, the phase isn't done.
2. **Each phase adds visible user value** (even Phase 0 — the tab bar itself is a visible milestone).
3. **No phase exceeds ~1 working week of focused effort.** If a tab doesn't fit, split it.
4. **Every merge maintains**: zero `print`, zero force-unwraps, SwiftLint clean, ≥ 70% security coverage, ≥ 50% new use-case coverage.
5. **Existing files are reused, not rewritten.** See [01-architecture-delta.md](01-architecture-delta.md).

## Phase summary

| # | Phase | Scope | Visible outcome | Risk |
|---|---|---|---|---|
| 0 | Architecture delta | `RootTabCoordinator`, 5 empty child coordinators, route changes, `AppContainer` additions | Tab bar appears; each tab either shows placeholder or reuses existing screen. Flagship still ships via Transactions tab | Low |
| 1 | Transactions — absorb flagship + QR | Move flagship into Transactions tab; add `QRScannerView` (AVFoundation); add `PayViaUPIUseCase` + UPI send flow | Full payment-flow surface except bills/recharge/travel | Medium (camera + permissions) |
| 2 | Transactions — bills + recharge | Bill categories, billers, bill fetch/pay, saved bills, recharge home + plans + checkout | Paytm-parity bills & recharge | Medium (data volume) |
| 3 | Transactions — travel + unified history | Train / flight search + booking flows; unified transaction history with filters | Travel breadth; "see all" history | Medium (fixtures + forms) |
| 4 | Home tab | Greeting, net-worth hero (reuse), quick-actions grid, accounts strip, upcoming-bills widget, recent people, offers, notifications list | "This looks like a real super-app" moment | Low (mostly composition) |
| 5 | Accounts tab | Cards, card detail with PAN reveal, mini statement, bill management, mandates, statements | CRED-quality card surface | Medium (KeychainService ACL edge cases) |
| 6 | Wealth tab | Portfolio snapshot, asset-class breakdown, holdings, holding detail with charts, SIPs, goals, link flows | INDmoney-style wealth dashboard | High (most surface, most charts) |
| 7 | Profile tab | Header, personal details, addresses, beneficiaries, settings subhub (App / Security / Payments / Privacy), support, legal, logout | Consolidated settings hub; delete-account flow | Low–Medium |
| 8 | Polish pass | Empty-state illustrations, haptic tuning, audit-log full view, offer strip, hide-amounts quick-toggle, README / GIF refresh | Portfolio-grade finish | Low |

Phases are not parallelisable — each depends on the previous tab coordinator being real. Phases 4–7 could swap order if priorities change (Home is the most visible to a reviewer; consider bringing it forward once Transactions is done).

## Phase 0 — Architecture delta

**Files to add:**
- `App/RootTabCoordinator.swift`
- `Presentation/RootTab/RootTabView.swift`
- `Presentation/RootTab/TabID.swift`
- `Presentation/HomeTab/HomeCoordinator.swift` (stub)
- `Presentation/WealthTab/WealthCoordinator.swift` (stub)
- `Presentation/TransactionsTab/TransactionsCoordinator.swift` (stub)
- `Presentation/AccountsTab/AccountsCoordinator.swift` (stub)
- `Presentation/ProfileTab/ProfileCoordinator.swift` (stub)

**Files to touch:**
- [AppCoordinator.swift](../FinVault/FinVault/App/AppCoordinator.swift) — extend `Route` with `.tabs`; post-unlock transitions to `.tabs`; logout discards `RootTabCoordinator`
- [FinVaultApp.swift](../FinVault/FinVault/App/FinVaultApp.swift) — root view swap when `root == .tabs`
- [AppContainer.swift](../FinVault/FinVault/DI/AppContainer.swift) — add `makeRootTabCoordinator()` + one stub factory per tab

**Placeholder content per tab:**
- Home: renders existing [DashboardView](../FinVault/FinVault/Presentation/Dashboard/DashboardView.swift) directly (looks like today + a tab bar)
- Wealth: empty state "Coming soon"
- Transactions: has a single "New transfer" CTA that presents the existing `TransferContainerView` — flagship flow preserved
- Accounts: renders first account as `AccountDetailView` (reused)
- Profile: renders existing [SettingsView](../FinVault/FinVault/Presentation/Settings/SettingsView.swift) directly

**Tests to add:**
- `RootTabCoordinatorTests` — start on Home, `switchTo(.wealth)` updates `selectedTab`, logout clears children
- XCUITest update: flagship test opens via Transactions tab's "New transfer" button (one extra tap)

**Verification:**
- `xcodebuild test` passes
- App launches, unlocks, tab bar visible with 5 tabs, each tab renders its placeholder or reused screen
- Flagship transfer still works end-to-end

**Estimated effort:** 1–1.5 days

---

## Phase 1 — Transactions: absorb flagship + QR + UPI send

**Files to add (feature):**
- `Domain/UseCases/ScanQRUseCase.swift` + protocol
- `Domain/UseCases/PayViaUPIUseCase.swift` + protocol
- `Domain/UseCases/RequestMoneyUseCase.swift` + protocol
- `Domain/Entities/PaymentIntent.swift`, `PaymentReceipt.swift`
- `Domain/Repositories/PaymentsRepository.swift` + protocol
- `Domain/Repositories/UPIAccountsRepository.swift` + protocol
- `Data/Repositories/MockPaymentsRepository.swift`
- `Data/Repositories/MockUPIAccountsRepository.swift`
- `Data/Fixtures/PaymentsFixture.json`
- `Presentation/TransactionsTab/TransactionsTabView.swift` + VM (root)
- `Presentation/TransactionsTab/SendMoneyUPI/*` (form view + VM + review sheet)
- `Presentation/TransactionsTab/SendMoneyContact/*`
- `Presentation/TransactionsTab/RequestMoney/*`
- `Presentation/TransactionsTab/QR/QRScannerView.swift` + VM (AVFoundation)
- `Presentation/TransactionsTab/QR/QRScannerOverlay.swift`
- `Presentation/Common/AmountLabel.swift`

**Files to touch:**
- `AppContainer.swift` — factories for new use cases + repos
- `Info.plist` — add `NSCameraUsageDescription` with clear copy
- `VaultError.swift` — add `.upi(UPIFailure)` and `.camera(CameraFailure)` cases (additive)
- `AuditEvent.Kind` — add `.upiPayment`, `.collectRequest`, `.qrScanned` (additive)

**Security:**
- Extend biometric re-auth matrix implementation: each use case calls `BiometricAuthenticator.authenticate(reason:)` before execute
- `AppAttestService.assertion(for:)` call before send (logged in mock mode)

**Tests:**
- `ScanQRUseCaseTests` — valid / invalid / expired / non-UPI scheme
- `PayViaUPIUseCaseTests` — biometric required, receipt shape, audit event
- `RequestMoneyUseCaseTests`
- `QRScannerViewModelTests` — permission states, recognition callback
- `TransactionsTabViewModelTests` — root state transitions
- XCUITest: `QRPermissionDeniedUITest`, `SendUPIHappyPathUITest` (biometric stubbed to succeed)
- Existing flagship XCUITest updated to open via Transactions tab root

**Verification:**
- Can scan (or launch-arg fake) a QR → review → biometric → success
- Can type VPA → review → biometric → success
- Camera permission denied screen renders with Settings deep-link
- Flagship transfer still passes via Transactions tab's "To Bank" hero tile

**Estimated effort:** 3–4 days

---

## Phase 2 — Transactions: bills + recharge

**Files to add:**
- `Domain/Entities/Biller.swift`, `SavedBill.swift`, `MobileOperator.swift`, `RechargePlan.swift`
- `Domain/Repositories/BillersRepository.swift`, `OperatorsRepository.swift`
- `Domain/UseCases/PayBillUseCase.swift`, `RechargeUseCase.swift`, `LoadSavedBillsUseCase.swift`
- `Data/Repositories/MockBillersRepository.swift`, `MockOperatorsRepository.swift`
- `Data/Fixtures/BillersFixture.json`, `OperatorsFixture.json`
- `Presentation/TransactionsTab/Bills/*` (home, category list, biller list, bill fetch, bill payment flow)
- `Presentation/TransactionsTab/Recharge/*` (home, operator picker, plans, checkout)

**Security:**
- `AuditEvent.Kind` — add `.billPayment`, `.rechargePurchase`
- `VaultError` — add `.bill(BillFailure)`, `.recharge(RechargeFailure)`

**Tests:**
- Repository tests (filter by category, search, operator detection logic)
- Use case tests (biometric + audit + receipt)
- VM tests for each sub-flow's state machine
- XCUITest: `BillPaymentHappyPathUITest`, `RechargeHappyPathUITest`

**Verification:**
- Can traverse category grid → biller list → bill fetch → pay
- Recharge: phone → operator detected → plans → checkout → success
- Saved bills visible in bills home

**Estimated effort:** 3–4 days

---

## Phase 3 — Transactions: travel + unified history

**Files to add:**
- `Domain/Entities/TrainStation.swift`, `Airport.swift`, `TrainSearchQuery.swift`, `TrainOption.swift`, `FlightSearchQuery.swift`, `FlightOption.swift`, `TravelBooking.swift`
- `Domain/Repositories/TrainsRepository.swift`, `FlightsRepository.swift`, `BookingsRepository.swift`
- `Domain/UseCases/SearchTrainsUseCase.swift`, `BookTrainUseCase.swift`, `SearchFlightsUseCase.swift`, `BookFlightUseCase.swift`, `LoadTransactionHistoryUseCase.swift`
- `Data/Repositories/MockTrainsRepository.swift`, `MockFlightsRepository.swift`, `MockBookingsRepository.swift`
- `Data/Fixtures/TravelFixture.json`
- `Presentation/TransactionsTab/Travel/*` (home, train search, train results, train booking review, flight search, flight results, flight booking review, booking confirmation)
- `Presentation/TransactionsTab/History/*` (unified list, filter sheet, transaction detail)

**Security:**
- `AuditEvent.Kind` — add `.travelBooking`
- `VaultError` — add `.travel(TravelFailure)`

**Tests:**
- Typeahead search tests (stations / airports)
- Booking use-case tests (biometric + reference generation)
- History filter tests (date range, kinds, accounts)
- VM tests per flow

**Verification:**
- Train: search → results with class pills → booking review → biometric → mocked PNR
- Flight: search → results → booking review → biometric → mocked ref
- Unified history shows all payment kinds; filter works

**Estimated effort:** 3–4 days

**After Phase 3**: Transactions tab is functionally complete.

---

## Phase 4 — Home tab

**Files to add:**
- `Domain/UseCases/LoadHomeSnapshotUseCase.swift` (composes existing + new use cases)
- `Domain/Entities/HomeSnapshot.swift`
- `Domain/Entities/Offer.swift`, `Notification.swift`
- `Domain/Repositories/OffersRepository.swift`, `NotificationsRepository.swift`
- `Data/Repositories/MockOffersRepository.swift`, `MockNotificationsRepository.swift`
- `Data/Fixtures/OffersFixture.json`, `NotificationsFixture.json`
- `Presentation/HomeTab/HomeTabView.swift` + VM
- `Presentation/HomeTab/HomeHeroView.swift` (reuses Dashboard chart logic)
- `Presentation/HomeTab/QuickActionsGrid.swift`
- `Presentation/HomeTab/AccountsStrip.swift`
- `Presentation/HomeTab/UpcomingBillsWidget.swift`
- `Presentation/HomeTab/RecentPeopleRow.swift`
- `Presentation/HomeTab/OffersStrip.swift`
- `Presentation/HomeTab/NotificationsListView.swift` + VM
- `Presentation/Common/ActionTile.swift`

**Touches:**
- `RootTabCoordinator` — deep-link methods for each quick-action tile
- `AppContainer` — new factories

**Security:**
- Hide-amounts preference honoured by `HomeHeroView` and `AccountsStrip`

**Tests:**
- `LoadHomeSnapshotUseCaseTests` (fan-out composition, partial failures)
- `HomeTabViewModelTests` (state transitions)
- XCUITest: `HomeSmokeUITest` — tap a quick action, verify it deep-links correctly

**Verification:**
- Open app → unlock → Home tab with hero + quick-actions + accounts strip + upcoming bills + recent people + offers
- Tap net worth → Wealth tab opens
- Tap a quick-action tile → Transactions tab opens on correct route
- Tap notification bell → pushes notifications list

**Estimated effort:** 2–3 days

---

## Phase 5 — Accounts tab

**Files to add:**
- `Domain/Entities/CreditCard.swift`, `Statement.swift`, `AutopayMandate.swift`
- `Domain/Repositories/CardsRepository.swift`, `StatementsRepository.swift`, `MandatesRepository.swift`
- `Domain/UseCases/LoadAccountsOverviewUseCase.swift`, `LoadCardDetailUseCase.swift`, `RevealCardPANUseCase.swift`, `CreateAutopayMandateUseCase.swift`, `RevokeAutopayMandateUseCase.swift`, `LoadStatementsUseCase.swift`
- `Data/Repositories/MockCardsRepository.swift`, `MockStatementsRepository.swift`, `MockMandatesRepository.swift`
- `Data/Fixtures/CardsFixture.json`, `MandatesFixture.json`
- `Presentation/AccountsTab/AccountsTabView.swift` + VM
- `Presentation/AccountsTab/CardDetail/*`
- `Presentation/AccountsTab/BillsManagement/*`
- `Presentation/AccountsTab/Mandates/*`
- `Presentation/AccountsTab/Statements/*`
- `Presentation/Common/CardVisual.swift`

**Security:**
- Card PAN stored in Keychain under biometric ACL; `RevealCardPANUseCase` gates access
- Mandate creation / revocation require biometric; audit events added
- `AuditEvent.Kind` — add `.cardPANRevealed`, `.autopayCreated`, `.autopayRevoked`

**Tests:**
- `RevealCardPANUseCaseTests` — biometric success / cancelled / lockout
- `CreateAutopayMandateUseCaseTests`
- VM tests for card detail (reveal / auto-mask timing)
- XCUITest: `AccountsSmokeUITest` — open card, reveal PAN (stub succeed), verify auto-mask after 15s

**Verification:**
- Cards visible with gradient; tap → detail; reveal PAN works + auto-masks
- Bill management: upcoming calendar + saved bills
- Mandate create + revoke flows
- Statement list + mocked share

**Estimated effort:** 3–4 days

---

## Phase 6 — Wealth tab

**Files to add:**
- `Domain/Entities/AssetClass.swift`, `PortfolioSnapshot.swift`, `AssetClassSummary.swift`, `Holding.swift`, `PricePoint.swift`, `MutualFundScheme.swift`, `NPSAccount.swift`, `EPFAccount.swift`, `FixedDeposit.swift`, `SIP.swift`, `FinancialGoal.swift`
- `Domain/Repositories/PortfolioRepository.swift`, `HoldingsRepository.swift`, `NPSRepository.swift`, `EPFRepository.swift`, `SIPsRepository.swift`, `GoalsRepository.swift`
- `Domain/UseCases/LoadPortfolioUseCase.swift`, `LoadHoldingsForClassUseCase.swift`, `LoadHoldingDetailUseCase.swift`, SIP use cases, Goal use cases, `LinkNPSAccountUseCase.swift`, `LinkEPFAccountUseCase.swift`
- `Data/Repositories/MockPortfolioRepository.swift`, etc.
- `Data/Fixtures/PortfolioFixture.json`
- `Presentation/WealthTab/WealthTabView.swift` + VM (root)
- `Presentation/WealthTab/Breakdown/*` (allocation donut, class cards)
- `Presentation/WealthTab/Holdings/*`
- `Presentation/WealthTab/HoldingDetail/*`
- `Presentation/WealthTab/SIPs/*`
- `Presentation/WealthTab/Goals/*` (list, detail, editor)
- `Presentation/WealthTab/LinkFlows/*` (consent sheet)
- `Presentation/Common/AssetClassCard.swift`
- `Presentation/Common/ProgressRing.swift`

**Security:**
- Link flows biometric-gated; audit `wealthAccountLinked`
- SIP pause/resume/cancel biometric; new audit kinds `.sipPaused`, `.sipResumed`, `.sipCancelled`
- SEBI disclaimer on every Wealth screen

**Tests:**
- Portfolio sum logic (value across classes sums to net worth)
- Holding detail use case (linked SIPs, price history)
- Goal progress math
- XCUITest: `WealthSmokeUITest` — hero renders, donut renders, tap class, tap holding, chart visible

**Verification:**
- Hero with chart, donut, breakdown cards
- Per-class holdings with sort
- Holding detail with 90d chart
- SIPs list + pause with biometric
- Goals create + edit + delete
- Link account flows complete (mocked)

**Estimated effort:** 4–5 days (largest phase)

---

## Phase 7 — Profile tab

**Files to add:**
- `Domain/Entities/UserProfile.swift`, `Address.swift`, `Beneficiary.swift`, `UserPreferences.swift`, `KYCStatus.swift`, `MaskedIdentifier.swift`
- `Domain/Repositories/UserProfileRepository.swift`, `AddressesRepository.swift`, `BeneficiariesRepository.swift`, `UserPreferencesRepository.swift`
- `Domain/UseCases/LoadProfileUseCase.swift`, `UpdateProfileUseCase.swift`, address use cases, beneficiary use cases, `UpdatePreferencesUseCase.swift`, `ExportDataUseCase.swift`, `DeleteAccountUseCase.swift`
- `Data/Repositories/MockUserProfileRepository.swift`, etc.
- `Data/Fixtures/ProfileFixture.json`, `AddressesFixture.json`, `BeneficiariesFixture.json`
- `Presentation/ProfileTab/ProfileTabView.swift` + VM
- `Presentation/ProfileTab/PersonalDetails/*`
- `Presentation/ProfileTab/Addresses/*`
- `Presentation/ProfileTab/Beneficiaries/*`
- `Presentation/ProfileTab/Settings/*` (Hub, App, Security, Payments, Privacy)
- `Presentation/ProfileTab/AuditLog/*` (full list view)
- `Presentation/ProfileTab/Support/*`
- `Presentation/ProfileTab/Legal/*` (bundled markdown views)

**Touches:**
- The existing [SettingsView](../FinVault/FinVault/Presentation/Settings/SettingsView.swift) is **not rewritten** — it's hosted at `Settings → Security`. Its imports and VM are unchanged; only the navigation host changes.

**Security:**
- Every sensitive edit biometric-gated; audit events (`profileEdited`, `addressEdited`, `beneficiaryAdd`, `beneficiaryRemove`, `paymentLimitsChanged`, `dataExportRequested`, `accountDeletionRequested`)
- Reveal PAN / Aadhaar same 15-second auto-mask pattern as Accounts tab

**Tests:**
- Profile update use case tests (biometric required, field validation)
- Preferences tests (hide-amounts propagation to other tabs)
- Delete-account two-step flow tests
- XCUITest: `ProfileSmokeUITest` — toggle hide-amounts, verify Home hero masks instantly

**Verification:**
- Edit name / email / phone works
- Addresses CRUD works
- Beneficiaries CRUD works
- Settings → Security shows existing content unchanged
- Hide-amounts toggle masks amounts app-wide
- Delete-account two-step flow reaches final confirm
- Logout clears session + returns to Unlock

**Estimated effort:** 3–4 days

---

## Phase 8 — Polish pass

**Work items:**
- Empty-state illustrations (SF Symbols-based compositions) across every empty state
- Haptic tuning: verify every mapping in [02-ux-design-system.md](02-ux-design-system.md)
- Audit log full view with pagination
- Offer dismissal persistence
- Hide-amounts quick-toggle (long-press on Home hero — stretch)
- README refresh: screenshots per tab, new architecture diagram
- GIF of scan-and-pay flow (replaces current transfer-only GIF)
- Bundle a sample TestFlight build
- Open-source licences page content

**Verification:**
- README walk-through reads well
- Every empty state has a custom illustration
- No ad-hoc colours / magic numbers in new code (all via tokens)
- Final coverage pass: security ≥ 70%, use cases ≥ 50%

**Estimated effort:** 2–3 days

---

## Total effort estimate

| Phases | Effort |
|---|---|
| 0–3 (Architecture + Transactions) | 10–13 days |
| 4 (Home) | 2–3 days |
| 5 (Accounts) | 3–4 days |
| 6 (Wealth) | 4–5 days |
| 7 (Profile) | 3–4 days |
| 8 (Polish) | 2–3 days |
| **Total** | **24–32 focused working days (~5–6 weeks)** |

That's ~10× the original 18-hour demo budget, proportional to a ~10× surface expansion. Phases can be parked between — each leaves the app demoable.

## Go / no-go gates

Before starting a tab's phase:

- [ ] UX references in the tab's doc have URLs filled in by user (see [02-ux-design-system.md](02-ux-design-system.md))
- [ ] Open questions in the tab's doc are resolved (or explicitly deferred with notes)
- [ ] Required fixtures exist or are scoped for creation in the phase
- [ ] Any new `AuditEvent.Kind` and `VaultError` cases are listed in [03-security-and-compliance.md](03-security-and-compliance.md)

Before merging a tab's phase:

- [ ] Tab's acceptance-criteria checklist in its doc is green
- [ ] Coverage targets met
- [ ] Flagship transfer test green
- [ ] SwiftLint clean
- [ ] Manual smoke on iOS 17 simulator

## Parallelisation (if more than one person)

- Phases 0–3 are serial — one person owns Transactions through Phase 3
- After Phase 3, Home / Accounts / Wealth / Profile can be built in any order by independent contributors
- Phase 8 (polish) requires all previous phases merged

## Out-of-phase work (nice-to-haves, not blocking)

- Localisation scaffolding (strings extracted per phase so we can ship Hindi later)
- SwiftData migration if performance demands it (currently SecureStoreActor holds everything in memory with Codable seal/open)
- WidgetKit home-screen widget (Phase 8 stretch)
- Live Activities for in-progress payments (Phase 8 stretch)

## Open questions

1. Ship Phase 0 + Phase 1 as a single "preview" TestFlight milestone, or keep a TestFlight per phase? (Default: preview after Phase 3 when Transactions is whole; another after Phase 7 when all tabs exist.)
2. Re-order Home before Transactions-bills/recharge/travel, since Home is the most visible tab to a reviewer? (Default: no — Home depends on the bills/notifications/offers repos which Phases 2–3 create; moving Home earlier means stubbing those repos twice.)
3. Add a `main` branch protection so each phase lands via PR review? (Default: yes; out of scope of this doc but worth tracking.)
