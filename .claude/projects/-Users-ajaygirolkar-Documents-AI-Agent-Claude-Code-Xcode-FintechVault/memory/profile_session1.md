---
name: Profile Tab — Sessions 1 & 2 Progress
description: Domain layer + full Presentation layer Part 1 for Profile tab — coordinator, viewModel, header card, root view, stubs — BUILD SUCCEEDED
type: project
---

## What was done (Session 1 — Domain + Data layer)

### New Domain Entities (`Domain/Entities/ProfileEntities.swift`)
- `UserProfile` (fullName, displayName, DOB, email, phone, primaryUPIID, pan, aadhaar, kycStatus)
- `MaskedIdentifier` (masked display string + plaintext)
- `KYCStatus` enum (full/minimum/pending/rejected)
- `Address` (id, label, line1, line2, city, state, pincode, isPrimary)
- `AppTheme` enum (system/light/dark)
- `LockTimer` enum (15s/30s/60s/never)
- `NotificationPreferences` struct
- `PaymentPreferences` struct (defaultUPIID, per-txn limit, daily limit, OTP threshold)
- `SupportTicket` with `TicketStatus` enum
- `SensitiveField` enum (pan/aadhaar)

### Extended existing files
- `AuditEvent.Kind` — added: beneficiaryRemoved, aadhaarRevealed, profileEdited, addressEdited, paymentLimitsChanged, dataExportRequested, accountDeletionRequested
- `Beneficiary` — added: isFavourite (default false), bankName?, accountNumberSuffix?, ifsc?
- `BeneficiariesRepositorying` — added: fetchAll(), add(), update(), remove(), setFavourite()
- `UserPreferences` (Shared) — added: theme, lockTimer, notifTransactionAlerts, notifPromotionalOffers, notifSecurityAlerts, notifBillReminders, screenshotWarning
- `SettingsView.swift` — updated exhaustive switch for new AuditEvent.Kind cases

### New Domain Repository Protocols
- `UserProfileRepositorying` — fetchProfile/updateProfile/fetchPaymentPreferences/updatePaymentPreferences/fetchSupportTickets/saveSupportTicket/deleteAllData
- `AddressesRepositorying` — fetchAll/upsert/delete/setPrimary

### New Domain Use Cases (all in `Domain/UseCases/`)
- `LoadProfileUseCase` — async parallel fetch of profile + addresses + beneficiaries + payment prefs → `ProfileSnapshot`
- `UpdateProfileUseCase` — biometric required, writes `profileEdited` audit event
- `UpsertAddressUseCase` — biometric required, upsert/delete/setPrimary, writes `addressEdited` audit
- `ManageBeneficiariesUseCase` — biometric on write ops, writes beneficiary audit events
- `RevealSensitiveFieldUseCase` — biometric required, handles pan/aadhaar, writes audit
- `ExportDataUseCase` — biometric required, returns mock job ID, writes `dataExportRequested` audit
- `DeleteAccountUseCase` — fetchBlockingDues() (mocked), finalDelete() with biometric
- `UpdatePaymentPreferencesUseCase` — biometric required, writes `paymentLimitsChanged` audit

### New Mock Repositories (`Data/Repositories/`)
- `MockUserProfileRepository` — in-memory, seeded with "Rohan Sharma" fixture
- `MockAddressesRepository` — in-memory, seeded with Home + Office addresses
- `MockBeneficiariesRepository` — refactored to `final class`, implements all new CRUD methods

### DI Wiring (`DI/AppContainer.swift`)
- Added lazy `userProfileRepository` and `addressesRepository`
- Added factory methods: makeLoadProfileUseCase, makeUpdateProfileUseCase, makeUpsertAddressUseCase, makeManageBeneficiariesUseCase, makeRevealSensitiveFieldUseCase, makeExportDataUseCase, makeDeleteAccountUseCase, makeUpdatePaymentPreferencesUseCase

### Route Enum (`Features/ProfileTab/ProfileRoute.swift`)
- `ProfileRoute` enum — all 17 routes from spec
- `ProfileSheet` enum — confirmLogout, confirmDeleteAccount, revealPAN, revealAadhaar

**Build status: SUCCEEDED**

---

## What was done (Session 2 — Presentation Layer Part 1)

### New: `Features/ProfileTab/ProfileViewModel.swift`
- `@Observable @MainActor final class ProfileViewModel`
- State: `.loading | .loaded(ProfileSnapshot) | .error(VaultError)`
- `showLogoutConfirmation: Bool` — drives confirmationDialog in RootView
- Init: `(useCase:, onNavigate:, onLogout:)` — navigation via injected closure
- Methods: `onAppear()`, `navigate(to:)`, `confirmLogout()`, `cancelLogout()`, `logout()`

### New: `Features/ProfileTab/ProfileHeaderCard.swift`
- Avatar circle with initials (first + last letter, uppercased)
- Full name + conditional `@displayName` if different
- `Label(primaryUPIID, systemImage:)` + KYC badge (Capsule, color-coded)
- KYC colors: full=green, minimum=amber, pending=orange, rejected=red
- Preview uses `MockUserProfileRepository.seedProfile()`

### New: `Features/ProfileTab/ProfileRootView.swift`
- Follows `TransactionsRootView` pattern: `@State private var viewModel`, created in `init(coordinator:)` with `[weak coordinator]` capture
- Sections: My Profile (3 rows), Payments (1), Settings (3), Support (2), Legal (3), Log Out button
- Each row: icon + title + optional subtitle + chevron via `navRow(…)` helper
- Header card embedded in list with zero insets, clear background
- `confirmationDialog` bound to `viewModel.showLogoutConfirmation`

### Rewritten: `Features/ProfileTab/ProfileTabCoordinator.swift`
- `var path: [ProfileRoute]` + `var sheet: ProfileSheet?`
- `let onLogout: () -> Void` — internal, accessible to RootView init
- `let settingsViewModel: SettingsViewModel` — used by `.settingsSecurity` route
- Methods: `push(_:)`, `popToRoot()`, `dismissSheet()`
- `var appContainer: AppContainer { container }`

### Rewritten: `Features/ProfileTab/ProfileTabView.swift`
- `NavigationStack(path: $coordinator.path)` + `ProfileRootView(coordinator:)`
- `navigationDestination(for: ProfileRoute.self)` — all 17 cases covered
- `.settingsSecurity` → `SettingsView(viewModel: coordinator.settingsViewModel)`
- All other routes → `ProfileSubScreenStub(title:)` stubs
- `.sheet(item: $coordinator.sheet)` — revealPAN/revealAadhaar/confirmDeleteAccount → stubs; confirmLogout → EmptyView (handled in RootView)

### New: `Features/ProfileTab/ProfileSubScreenStubs.swift`
- `ProfileSubScreenStub` — `ContentUnavailableView` with hammer icon for all unimplemented routes

**Build status: SUCCEEDED**

---

## TODO for Session 3 — Presentation Part 2
- PersonalDetailsView + PersonalDetailsViewModel (reveal PAN/Aadhaar + edit flow)
- AddressesListView + AddressEditorView + ViewModels
- BeneficiariesListView + BeneficiaryEditorView + ViewModels

## TODO for Session 4 — Presentation Part 3
- SettingsHubView
- SettingsAppView (theme picker, lock timer, notification toggles)
- SettingsSecurityView (re-hosts existing SettingsView content)
- SettingsPaymentsView (UPI ID, per-txn limit, daily limit, OTP threshold)
- SettingsPrivacyView (export data + delete account two-step)

## TODO for Session 5 — Presentation Part 4
- FullAuditLogView (paginated, filter by outcome)
- SupportHubView + SupportTicketView
- LegalHubView + bundled markdown screens (Terms, Privacy, Licences)
