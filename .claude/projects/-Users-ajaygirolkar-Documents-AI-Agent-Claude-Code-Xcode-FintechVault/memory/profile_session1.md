---
name: Profile Tab — Session 1 Progress
description: Domain layer for Profile tab (50-tab-profile.md) — entities, protocols, use cases, mock repos, DI wiring — BUILD SUCCEEDED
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

## TODO for Session 2 — Presentation Layer Part 1
1. Rewrite `ProfileTabCoordinator` — NavigationStack state, all route factory methods
2. `ProfileRootView` — header card + section list (replaces current thin ProfileTabView)
3. `ProfileViewModel` — loads ProfileSnapshot, handles logout, sheet state
4. `ProfileHeaderCard` — avatar initials, name, UPI ID, KYC badge component
5. Wire `ProfileTabView` to use new coordinator + view model

## TODO for Session 3 — Presentation Part 2
- PersonalDetailsView + PersonalDetailsViewModel (with reveal + edit)
- AddressesListView + AddressEditorView + ViewModels
- BeneficiariesListView + BeneficiaryEditorView + ViewModels

## TODO for Session 4 — Presentation Part 3
- SettingsHubView
- SettingsAppView (theme, lock timer, notif toggles)
- SettingsSecurityView (re-hosts existing SettingsView content)
- SettingsPaymentsView
- SettingsPrivacyView (delete account two-step)

## TODO for Session 5 — Presentation Part 4
- FullAuditLogView (paginated, filter by outcome)
- SupportHubView + SupportTicketView
- LegalHubView + bundled markdown screens (Terms, Privacy, Licences)
