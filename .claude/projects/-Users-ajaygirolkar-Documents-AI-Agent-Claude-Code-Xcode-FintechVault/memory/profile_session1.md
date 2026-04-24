---
name: Profile Tab — Sessions 1–3a Progress
description: Domain layer + Presentation layer through Session 3a — PersonalDetails + Addresses wired; Beneficiaries next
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

## What was done (Session 3a — Presentation Part 2a: PersonalDetails + Addresses)

### New: `Features/ProfileTab/PersonalDetailsViewModel.swift`
- State: loading/loaded(UserProfile)/error
- Edit mode: `isEditing` bool + draft fields (fullName, displayName, email, phone)
- Reveal: `panReveal`/`aadhaarReveal` as `RevealState` (.masked/.revealed(String))
- 15-second auto-mask via `Task.sleep` in `scheduleMask(for:)`
- Uses: LoadProfileUseCasing, UpdateProfileUseCasing, RevealSensitiveFieldUseCasing

### New: `Features/ProfileTab/PersonalDetailsView.swift`
- `Form` with sections: Name, Contact, UPI, Identity
- Edit mode: toolbar Edit/Save/Cancel, inline `TextField` replacements
- `revealRow` helper: masked value + "Reveal" button → switches to plaintext on success
- Alert binding for `errorAlert`; toolbar spinner when `isWorking`
- Accessibility label on revealed fields

### New: `Features/ProfileTab/AddressesListViewModel.swift`
- State: loading/empty/loaded([Address])/error
- Uses LoadProfileUseCase for reads, UpsertAddressUseCase for delete/setPrimary
- `addNew()` / `edit(_:)` navigate via injected `onNavigate` closure

### New: `Features/ProfileTab/AddressesListView.swift`
- `List` with `AddressRow` (star icon for primary, label, formatted address)
- Swipe-to-delete (trailing), swipe-to-set-primary (leading, orange star)
- `+` toolbar button for add new
- Empty state: `ContentUnavailableView`

### New: `Features/ProfileTab/AddressEditorViewModel.swift`
- `addressID: UUID?` — nil = new, non-nil = edit (loads existing on appear)
- Form fields: label, line1, line2, city, stateField, pincode
- `canSave` computed: all required fields non-empty
- `didSave: Bool` drives auto-dismiss in view

### New: `Features/ProfileTab/AddressEditorView.swift`
- `Form` with Label + Address sections
- Toolbar Save button (disabled when !canSave or isSaving)
- `.onChange(of: viewModel.didSave)` → dismiss on success

### Updated: `Features/ProfileTab/ProfileTabView.swift`
- `.personalDetails` → `PersonalDetailsView`
- `.addressesList` → `AddressesListView`
- `.addressEditor(let id)` → `AddressEditorView`
- All other routes still stub

### Updated: `Domain/Errors/VaultError.swift`
- Added `ValidationFailure.missingField` case

**Build status: TO BE VERIFIED**

---

## TODO for Session 3b — Beneficiaries

- `BeneficiariesListViewModel.swift` — load, delete, setFavourite, addNew, edit
- `BeneficiariesListView.swift` — list (favourites section first), swipe-delete, star toggle, + button
- `BeneficiaryEditorViewModel.swift` — new/edit: displayName, vpa, bankName, ifsc
- `BeneficiaryEditorView.swift` — Form with fields, biometric on save
- Wire `.beneficiariesList` and `.beneficiaryEditor` in ProfileTabView

## TODO for Session 4 — Settings Hub + App/Payments/Privacy screens

- SettingsHubView (hub rows)
- SettingsAppView (theme picker, lock timer, notification toggles)
- SettingsPaymentsView (default UPI, limits)
- SettingsPrivacyView (hide-amounts, export, delete account two-step)

## TODO for Session 5 — Audit Log + Support + Legal

- FullAuditLogView (paginated, filter by outcome)
- SupportHubView + SupportTicketView
- LegalHubView + bundled markdown screens
