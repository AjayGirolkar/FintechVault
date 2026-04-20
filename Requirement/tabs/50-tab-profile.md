---
doc: tabs/50-tab-profile
status: draft
owner: product
last-updated: 2026-04-20
---

# Profile Tab

## 1. Purpose & user story

> *As Rohan, Profile is where I update my phone/email, check KYC status, and manage who I send to. As Priya, it's where I set transaction limits and autopay defaults. As Arjun, it's where I review the audit log, rotate encryption keys, and verify that security toggles do what they say.*

Profile consolidates all **personal data, security controls, and preferences**. The existing [SettingsView](../../FinVault/FinVault/Presentation/Settings/SettingsView.swift) folds under Profile → Settings → Security — unchanged internally, re-hosted visually.

**Primary personas**: P3 (security-minded), P1 + P2 for personal detail upkeep.

## 2. Primary screens & navigation graph

```
ProfileTab (root)
  ├── Header card (avatar, name, UPI ID, KYC badge)
  ├── Personal details        → push(.personalDetails)
  │    └── Edit               → biometric → inline edit → save
  ├── Addresses               → push(.addressesList)
  │    └── Add / edit         → biometric → save / primary toggle
  ├── Beneficiaries           → push(.beneficiariesList)
  │    └── Add / edit / delete → biometric
  ├── Settings (hub)          → push(.settingsHub)
  │    ├── App                → push(.settingsApp)         (theme, language, lock timer, notifs)
  │    ├── Security           → push(.settingsSecurity)    ← EXISTING SettingsView moves here
  │    ├── Payments           → push(.settingsPayments)    (default UPI, limits, autopay defaults)
  │    └── Privacy            → push(.settingsPrivacy)     (hide-amounts, data export, delete)
  ├── Support                 → push(.supportHub)
  ├── Legal                   → push(.legalHub)
  └── Logout (tap) → confirm → AppCoordinator.logoutRequested
```

### Route enum

```swift
enum ProfileRoute: Hashable {
    case root
    case personalDetails
    case addressesList
    case addressEditor(addressID: UUID?)        // nil = new
    case beneficiariesList
    case beneficiaryEditor(beneficiaryID: UUID?)
    case settingsHub
    case settingsApp
    case settingsSecurity                        // hosts existing SettingsView content
    case settingsPayments
    case settingsPrivacy
    case auditLog                                // detail view with more than "last 20"
    case supportHub
    case supportTicket                           // mocked form
    case legalHub
    case legalTerms
    case legalPrivacyPolicy
    case legalLicences
}

enum ProfileSheet: Identifiable, Hashable {
    case confirmLogout
    case confirmDeleteAccount                    // mocked, two-step
    case revealPAN                                // biometric-gated tap-to-reveal
    case revealAadhaar
    var id: Self { self }
}
```

## 3. Feature list

### MVP (P0)

| # | Feature | Notes |
|---|---|---|
| P-M1 | Header card: avatar initials, full name, primary UPI ID, KYC badge | Tap → personal details |
| P-M2 | Personal details view | Name, DOB, email, phone, primary UPI ID, PAN (masked, tap-to-reveal), Aadhaar (masked, tap-to-reveal) |
| P-M3 | Edit name / email / phone | Biometric required; audit `profileEdited`; inline validation |
| P-M4 | Addresses list | Primary + others; add / edit / delete / set-primary |
| P-M5 | Beneficiaries list | Favourites on top; add / edit / delete; biometric |
| P-M6 | Settings → App | Theme (system / light / dark), notifications toggles, lock timer (15s / 30s / 60s / never) |
| P-M7 | Settings → Security | Reuses existing [SettingsView](../../FinVault/FinVault/Presentation/Settings/SettingsView.swift): biometric toggle, key rotation, audit log (last 20), logout |
| P-M8 | Settings → Payments | Default UPI account, per-txn limit, daily limit, large-amount OTP threshold (stretch), autopay defaults |
| P-M9 | Settings → Privacy | Hide-amounts toggle, data export (mocked), delete account (mocked two-step) |
| P-M10 | Full audit log screen (> last 20) | Paginated 50 at a time; filter by outcome |
| P-M11 | Support hub | Help center FAQ list (mocked), raise ticket (mocked form), chat (mocked entry-point) |
| P-M12 | Legal hub | Terms, Privacy Policy, Open-source licences — all bundled markdown |
| P-M13 | Logout | Confirm sheet → clears Keychain session → `AppCoordinator.logoutRequested` |
| P-M14 | KYC status badge + status-specific copy | "Full KYC" / "Minimum KYC" / "Pending" / "Rejected" with appropriate next-step CTA (mocked link) |
| P-M15 | Hide-amounts respected | Masks any amounts shown on Profile (transaction limits, mandate previews) |

### Future / Stretch (P1–P2)

| # | Feature | Notes |
|---|---|---|
| P-S1 | Avatar upload (PhotosPicker) | Privacy-sensitive; gated by biometric |
| P-S2 | Real Digilocker consent flow for KYC | Out of MVP; design the hooks |
| P-S3 | Document upload (mocked OCR) | Vision framework stretch; per original REQUIREMENTS cut |
| P-S4 | Export data as real archive (JSON / CSV / PDF) | PDF generation; stretch |
| P-S5 | Multi-language support (Hindi, Kannada, Tamil) | Localisation architecture in place; strings shipped later |
| P-S6 | Device list + remote sign-out (mocked) | Session entity needed |
| P-S7 | Linked external accounts management (Digilocker, Gmail for statements, etc.) | Stretch |
| P-S8 | Fraud reporting shortcut | Dedicated sheet with mocked case number |

## 4. UX references

> Review and confirm URLs before implementation.

| # | App / Shot | What to borrow | URL |
|---|---|---|---|
| 1 | Paytm — Profile | Header card hierarchy; KYC badge placement | _(user to confirm)_ |
| 2 | CRED — Profile | Quiet typography; section grouping | _(user to confirm)_ |
| 3 | Jupiter — Settings | Clean `Form` style with native dividers | _(user to confirm)_ |
| 4 | Apple Settings (iOS) | Icon + label + chevron list density (canonical) | (iOS system — no URL needed) |
| 5 | Dribbble — "kyc status card ui" | Status-pill design; minimal | _(user to confirm)_ |

**Pattern notes**: Profile is mostly native `Form` / `List` territory. No custom chrome on settings screens. Header card and KYC badge get the only custom design treatment; everything else leans on iOS system look.

## 5. Wireframe sketches

### Profile root

```
┌───────────────────────────────────────────┐
│ Profile                                   │
├───────────────────────────────────────────┤
│ ┌───────────────────────────────────────┐ │
│ │   ⬤ RS    Rohan Sharma                │ │
│ │           rohan@okhdfcbank             │ │
│ │           [ KYC · Full ✓ ]              │ │
│ └───────────────────────────────────────┘ │
│                                             │
│  Personal details               →          │
│  Addresses                      2 →        │
│  Beneficiaries                  8 →        │
│                                             │
│ ──                                          │
│                                             │
│  Settings                                   │
│  • App                          →          │
│  • Security                     →          │
│  • Payments                     →          │
│  • Privacy                      →          │
│                                             │
│ ──                                          │
│                                             │
│  Support                        →          │
│  Legal                          →          │
│                                             │
│  [ Log out ]                                │
└───────────────────────────────────────────┘
```

### Personal details

```
┌───────────────────────────────────────────┐
│ ‹ Personal details                 Edit  │
├───────────────────────────────────────────┤
│  Full name        Rohan Sharma            │
│  Display name     Rohan                   │
│  Date of birth    14 Aug 1997             │
│  Email            rohan@example.com       │
│  Phone            +91 98••• 3210          │
│  Primary UPI ID   rohan@okhdfcbank        │
│  PAN              •••••1234F    [ Reveal ]│
│  Aadhaar          •••• •••• 5678 [ Reveal ]│
│                                             │
│  🔒 Editing requires Face ID                │
└───────────────────────────────────────────┘
```

### Settings → Security (existing SettingsView)

```
┌───────────────────────────────────────────┐
│ ‹ Security                               │
├───────────────────────────────────────────┤
│  Biometric unlock                 [ on ]  │
│  Rotate encryption key            Rotate  │
│                                             │
│  Recent security events                     │
│  ● Unlock succeeded     2h ago             │
│  ● Transfer executed    Yesterday          │
│  ● Key rotated          Yesterday          │
│  ...  (last 20)                            │
│                                             │
│  [ See full audit log ]                    │
│                                             │
│  [ Log out ]                               │
└───────────────────────────────────────────┘
```

### Settings → Privacy

```
┌───────────────────────────────────────────┐
│ ‹ Privacy                                │
├───────────────────────────────────────────┤
│  Hide amounts on screen           [ on ]  │
│  App lock timer             30 seconds ▾ │
│  Screenshot warning               [ on ]  │
│                                             │
│  Data export (mocked)             Request │
│  Delete account (mocked)              ›   │
│                                             │
│  Data we store                    [info]   │
│  Your rights under DPDP Act 2023 [info]   │
└───────────────────────────────────────────┘
```

### Delete account (two-step, mocked)

```
┌───────────────────────────────────────────┐
│ ‹ Delete account                         │
├───────────────────────────────────────────┤
│  Deleting your account will remove all    │
│  saved payees, bills, and portfolio data  │
│  from this device.                         │
│                                             │
│  Outstanding dues must be cleared first:   │
│  • HDFC Credit card ₹12,340                │
│                                             │
│  This action cannot be undone.             │
│                                             │
│  [ I understand, continue ]                │
└───────────────────────────────────────────┘
                    ↓
┌───────────────────────────────────────────┐
│ ‹ Final confirmation                     │
├───────────────────────────────────────────┤
│  Type DELETE to confirm                    │
│  [ _________ ]                             │
│                                             │
│  🔒 Face ID required                       │
│  [ Delete my account ]                     │
└───────────────────────────────────────────┘
```

## 6. Data needs

See [04-data-model.md](../04-data-model.md). Profile-specific summary:

### Entities
New: `UserProfile`, `MaskedIdentifier`, `KYCStatus`, `Address`, `Beneficiary`, `UserPreferences`, `NotificationPreferences`. Reused: `AuditEvent`.

### Use cases
- `LoadProfileUseCasing`
- `UpdateProfileUseCasing` (biometric)
- `UpsertAddressUseCasing` / `DeleteAddressUseCasing` / `SetPrimaryAddressUseCasing`
- `ManageBeneficiariesUseCasing`
- `UpdatePreferencesUseCasing`
- `ExportDataUseCasing` (mocked)
- `DeleteAccountUseCasing` (mocked two-step)
- Reused: `RotateKeyUseCase`

### Repositories
New: `UserProfileRepository`, `AddressesRepository`, `BeneficiariesRepository`, `UserPreferencesRepository`. Reused: `AuditLogRepository`, `KeychainService`, `BiometricAuthenticator`, `CryptoService`.

## 7. Security hooks

| Action | Biometric | Audit |
|---|---|---|
| Reveal PAN | ✅ | `cardPANRevealed` (rename to `sensitiveFieldRevealed(.pan)` or keep card-specific — see open question) |
| Reveal Aadhaar | ✅ | `sensitiveFieldRevealed(.aadhaar)` |
| Edit name / email / phone / UPI ID | ✅ | `profileEdited` |
| Add / edit / delete address | ✅ | `addressEdited` |
| Add / delete beneficiary | ✅ | `beneficiaryAdd` / `beneficiaryRemove` |
| Toggle biometric unlock off (existing) | ✅ | `biometricToggled` |
| Rotate encryption key (existing) | ✅ | `keyRotated` |
| Change transaction limits | ✅ | `paymentLimitsChanged` (new kind; add to catalog) |
| Change default UPI account | ❌ | — (preference) |
| Toggle hide-amounts | ❌ | — (preference) |
| Change lock timer | ❌ | — (preference) |
| Data export (mocked) | ✅ | `dataExportRequested` |
| Delete account step 1 | ❌ | — |
| Delete account step 2 (final confirm) | ✅ | `accountDeletionRequested` |
| Logout | ❌ (existing confirmed without biometric) | `logout` (existing) |

Reveal interaction pattern (pan, aadhaar, card PAN): same 15-second auto-mask as [40-tab-accounts.md](40-tab-accounts.md).

Data export is mocked: VM generates a fake job ID, shows "Export requested — we'll email you (mocked)" toast, writes audit event.

## 8. Edge cases & states

| State | Cause | Behaviour |
|---|---|---|
| KYC pending | Fixture | Badge yellow; CTA "Complete KYC" → mocked consent flow |
| KYC rejected | Fixture | Badge red; copy "KYC was rejected. See reason" → mocked detail sheet |
| Biometric not enrolled | Device state | Settings → Security disables biometric toggle with copy "Enable Face ID in iOS Settings" |
| No addresses | Fresh user | Empty state "Add your home address" |
| No beneficiaries | Fresh user | Empty state "Your frequent payees will appear here" |
| Outstanding dues block deletion | Fixture has outstanding card due | Delete flow shows blocker list; cannot continue |
| Lockout | 3-strike | Biometric-required actions disabled with countdown |
| Offline | No cached profile | `ErrorView`; cached profile if available |
| Hide-amounts | Preference | Masks limits / mandate preview amounts |

## 9. Accessibility & localisation

- Header card: VoiceOver reads "Rohan Sharma, UPI rohan at okhdfcbank, KYC status full. Tap to view personal details."
- Reveal buttons: distinct labels — "Reveal PAN" / "Reveal Aadhaar" — each announces the reveal duration post-success.
- Settings → Security audit log rows are each an accessibility unit (event name + outcome + relative time).
- Delete-account two-step flow: final confirm button disabled until "DELETE" typed; disabled state announced.
- Dynamic Type: native `Form` handles most scaling; custom header card clamps name with `.lineLimit(2).minimumScaleFactor(0.7)`.
- Support + Legal screens: bundled markdown renders with system typography (`Text(.init(markdown:))`), honouring Dynamic Type automatically.

## 10. Acceptance criteria (MVP)

- [ ] Tab opens to header + sections: Personal details, Addresses, Beneficiaries, Settings, Support, Legal, Logout.
- [ ] Header shows avatar initials + name + UPI ID + KYC badge.
- [ ] Personal details screen renders all fields; PAN and Aadhaar masked by default.
- [ ] Reveal PAN / Aadhaar requires biometric; auto-masks after 15s; audit events written.
- [ ] Edit name / email / phone requires biometric; saves; audit event.
- [ ] Addresses: add / edit / delete / set-primary all work; biometric on write.
- [ ] Beneficiaries: add / favourite / delete all work; biometric on write.
- [ ] Settings → App: theme toggle persists; lock timer change persists; notification toggles persist.
- [ ] Settings → Security: renders existing `SettingsView` content; biometric toggle and key rotation still work; audit log shows last 20 events.
- [ ] Settings → Payments: default UPI account changeable; transaction limits editable (biometric); saves.
- [ ] Settings → Privacy: hide-amounts toggle masks amounts app-wide instantly; data export shows toast; delete account shows two-step flow and final confirm with biometric.
- [ ] Full audit log screen loads > 20 events with pagination.
- [ ] Support hub shows mocked FAQs; raising a ticket shows success toast.
- [ ] Legal hub shows Terms, Privacy Policy, Licences (all bundled markdown).
- [ ] Logout clears Keychain session and returns to Unlock screen.
- [ ] KYC badge colour matches status (green full / yellow minimum / yellow pending / red rejected).
- [ ] Dark mode + Dynamic Type (Accessibility3) render.
- [ ] VoiceOver walkthrough reaches every interactive element.
- [ ] Flagship transfer test still passes.

## 11. Open questions

1. Rename `cardPANRevealed` audit kind to the more general `sensitiveFieldRevealed(.pan | .aadhaar | .cardPAN | .cardCVV)`, or keep separate kinds? (Default: keep separate kinds for easier audit filtering — no nested params in a `String` raw value.)
2. KYC remediation flow for "Pending" / "Rejected" — mocked consent sheet or link-out placeholder? (Default: mocked consent sheet, mirrors Wealth's link flows.)
3. Delete-account mock: actually wipe local data (Keychain + SecureStoreActor) or just log and stop at the toast? (Default: wipe local data — it's a demo of the data-protection story.)
4. Theme: follow-system default or user's last choice? (Default: follow system; user can override.)
5. Support ticket: persist locally (so the user sees their ticket later) or fire-and-forget? (Default: persist in `SecureStoreActor` as a new namespace `.supportTickets` — demonstrates persistence + audit.)
