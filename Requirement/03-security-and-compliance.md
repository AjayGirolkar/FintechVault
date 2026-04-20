---
doc: 03-security-and-compliance
status: draft
owner: engineering + security
last-updated: 2026-04-20
---

# 03 — Security & Compliance

> The existing security layer (see [KeychainService](../FinVault/FinVault/Data/Security/KeychainService.swift), [BiometricAuthenticator](../FinVault/FinVault/Data/Security/BiometricAuthenticator.swift), [CryptoService](../FinVault/FinVault/Data/Security/CryptoService.swift), [AppAttestService](../FinVault/FinVault/Data/Security/AppAttestService.swift), [CertificatePinningValidator](../FinVault/FinVault/Data/Networking/CertificatePinningValidator.swift)) is **not rewritten**. This doc defines how the new tabs **reuse and extend** it.

## Threat model extension

Carry-forward from [REQUIREMENTS.md §8.1](../REQUIREMENTS.md):

| Threat | Existing mitigation |
|---|---|
| Device loss / casual attacker | Biometric unlock every foreground; passcode-set ACL; 3-strike lockout |
| Jailbreak / local data dump | AES-GCM at rest; key in Keychain w/ biometric ACL |
| Network MITM | SPKI certificate pinning |
| App impersonation | App Attest on cold launch + assertion on sensitive ops |
| Over-the-shoulder / screenshots | Blur overlay on backgrounding; tap-to-reveal amounts |
| Replay of sensitive actions | Biometric re-auth + 60s OTP TTL |

New threats introduced by the super-app surface:

| Threat | Mitigation |
|---|---|
| **Malicious QR code payload** — user scans crafted QR that impersonates trusted payee | Parse as UPI intent URL only; validate strict schema; show resolved payee name + VPA before confirm; biometric re-auth required to execute |
| **Autopay mandate abuse** — attacker creates recurring debit | Every new mandate requires biometric + dedicated audit event; cap on max per-txn amount |
| **KYC data exfiltration** — plaintext PAN/Aadhaar leak | PAN/Aadhaar masked in every list & detail view; full value accessed via tap-to-reveal with biometric; never logged (`privacy: .sensitive`) |
| **Beneficiary spoofing** — attacker adds a payee matching a trusted name | Adding a beneficiary requires biometric + a cooling-off "small amount first" nudge (informational, not enforced in MVP) |
| **Wealth data snooping** — portfolio values visible to shoulder surfers | Global "Hide amounts" toggle in Profile → Privacy masks all amounts with `••••••`; setting persisted |
| **Credential re-use via screenshots** | Sensitive screens mark themselves `sensitive`; app-level blur overlay on `willResignActive` already covers this |

## Biometric re-auth matrix

Every sensitive action maps to a re-auth requirement. The matrix below is **authoritative** — implementers must check it when wiring use cases.

| Flow | Biometric re-auth | OTP | App Attest assertion | Audit event |
|---|---|---|---|---|
| Unlock after foreground | ✅ (existing `UnlockUseCase`) | — | — | `unlockSucceeded` |
| Send money — flagship bank transfer | ✅ (existing) | ✅ (existing, 60s TTL) | ✅ | `transferExecuted` (existing) |
| Send money — UPI to VPA | ✅ | — | ✅ | `upiPayment` |
| Send money — UPI via QR | ✅ | — | ✅ | `upiPayment` |
| Send money — to saved beneficiary | ✅ | — | ✅ | `upiPayment` |
| Request money (collect request) | ✅ | — | — | `collectRequest` |
| Bill payment (any category) | ✅ | — | ✅ | `billPayment` |
| Mobile recharge | ✅ | — | — | `rechargePurchase` |
| Train / flight booking confirm | ✅ | — | ✅ | `travelBooking` |
| Add beneficiary | ✅ | — | — | `beneficiaryAdd` |
| Remove beneficiary | ✅ | — | — | `beneficiaryRemove` |
| Create autopay mandate | ✅ | — | ✅ | `autopayCreated` |
| Revoke autopay mandate | ✅ | — | — | `autopayRevoked` |
| Reveal full card PAN | ✅ | — | — | `cardPANRevealed` |
| Reveal CVV (future) | ✅ | — | — | `cardCVVRevealed` |
| Link wealth account (EPF/NPS/Demat — mocked consent) | ✅ | — | — | `wealthAccountLinked` |
| Change UPI PIN (mocked) | ✅ | — | — | `upiPINChanged` |
| Edit personal details (name, email, phone) | ✅ | — | — | `profileEdited` |
| Edit address | ✅ | — | — | `addressEdited` |
| Toggle biometric off | ✅ | — | — | `biometricToggled` |
| Rotate encryption key (existing) | ✅ | — | — | `keyRotated` (existing) |
| Data export (mocked) | ✅ | — | — | `dataExportRequested` |
| Delete account (mocked) | ✅ (twice; second tied to explicit confirmation) | — | — | `accountDeletionRequested` |
| Logout | — | — | — | `logout` (existing) |
| Read-only: view portfolio | — | — | — | — |
| Read-only: view account detail | — | — | — | — |
| Read-only: view audit log | — | — | — | — |

### Single biometric per flow

Where a flow has multiple steps (e.g. bill payment: select → enter amount → review → confirm), **biometric prompt fires on the final confirm**, not on each step. This matches NPCI UPI UX guidelines and the existing transfer flow.

### Large-amount threshold (stretch)

Optional second-factor (OTP) when transfer/bill amount exceeds a threshold (default: ₹50,000). MVP: biometric-only; stretch: flag in settings to enable OTP on large amounts.

## Audit event catalog (extended)

Extend [AuditEvent.swift](../FinVault/FinVault/Domain/Entities/AuditEvent.swift)'s `Kind` enum with additive cases. Existing cases stay.

```swift
extension AuditEvent {
    enum Kind: String, Codable, Sendable {
        // Existing (from REQUIREMENTS.md):
        case appLaunched
        case unlockSucceeded
        case unlockFailed
        case transferExecuted
        case transferFailed
        case keyRotated
        case logout

        // New:
        case upiPayment
        case collectRequest
        case billPayment
        case rechargePurchase
        case travelBooking
        case beneficiaryAdd
        case beneficiaryRemove
        case autopayCreated
        case autopayRevoked
        case cardPANRevealed
        case cardCVVRevealed           // future
        case wealthAccountLinked
        case upiPINChanged
        case profileEdited
        case addressEdited
        case biometricToggled
        case dataExportRequested
        case accountDeletionRequested
        case qrScanned                 // outcome = .ok when payload recognised
    }
}
```

Each event still has: `id`, `timestamp`, `kind`, `outcome (.ok | .failed)`, `detail: String?` (never contains PII, amounts, or tokens — only event-type specifics like *"bill category=electricity"*).

**Cap & retention**: existing rule — cap at 200, show last 20 in Settings. Applies to combined (existing + new) events.

## Sensitive field handling

| Field | In list | In detail | On export | On log |
|---|---|---|---|---|
| Card PAN | `•••• 4821` | Tap-to-reveal (biometric) → masked again after 15s | ❌ never | ❌ never |
| Card CVV | ❌ never | Never shown (stretch: tap-to-reveal) | ❌ never | ❌ never |
| Card expiry | visible | visible | ❌ | ❌ |
| UPI ID | masked (`r••••@okhdfcbank`) | full | ❌ | ❌ |
| UPI PIN | ❌ never | ❌ never | ❌ | ❌ |
| PAN (tax) | `•••••` (only last 4 visible in masked form) | Tap-to-reveal (biometric) | ❌ | ❌ |
| Aadhaar | `•••• •••• 1234` | Tap-to-reveal (biometric) | ❌ | ❌ |
| Bank account number | `XXXX4821` | Last 4 only; full never in-app | ❌ | ❌ |
| Amounts | visible (or masked by global toggle) | visible (or masked) | ❌ (stretch) | ❌ |
| Beneficiary name | visible | visible | — | masked |
| OTP (transfer) | displayed (demo) | displayed (demo) | ❌ | ❌ |
| Session tokens | — | — | — | `privacy: .private` |

### "Hide amounts" global toggle

New Profile → Privacy setting. When on, every `AmountLabel` renders `••••••` instead of the number. Toggle state lives in `UserPreferencesRepository` (new). Biometric NOT required to toggle (it's a display preference, not a credential).

## Pinned hosts (for future Remote repositories)

When the `-useRemoteRepo` launch argument wires a network-backed repository, each host below is added to the pinned list. Hosts are illustrative — not yet contracted.

| Repository | Illustrative host | Pin rotation note |
|---|---|---|
| Payments processor (UPI / transfer) | `api.finvault-payments.example` | 2 pins (current + next); rotate 60 days before expiry |
| Portfolio aggregator | `aggregator.finvault.example` | 2 pins |
| Travel OTA | `travel.finvault.example` | 2 pins |
| Biller switch (BBPS-style) | `bbps.finvault.example` | 2 pins |

All hosts validated through the existing [CertificatePinningValidator](../FinVault/FinVault/Data/Networking/CertificatePinningValidator.swift). No `SecTrustEvaluate` bypass in any new code path.

## App Attest usage

Existing `AppAttestService.prepare()` runs on cold launch. New guidance:

- **Attestation assertion** (`service.assertion(for:)`) is called before each sensitive network call marked "App Attest assertion" in the matrix above.
- In the mock era (no backend), assertion is generated but not sent; the call site logs `"attestation=assertion_generated"` at `privacy: .public`.
- When real backend exists, the assertion travels with the request as an HTTP header (`X-App-Attest-Assertion`).
- Simulator / unsupported devices: degrade gracefully (`.degradedAttestation` state). MVP does **not** block flows on degradation; a banner surfaces it. Real-money stretch: block flows.

## Screenshot / recording protection

Existing blur overlay on `willResignActive` in [FinVaultApp](../FinVault/FinVault/App/FinVaultApp.swift) (or added there). New rule: **every sensitive screen** — card detail, full PAN reveal, wealth portfolio with "Hide amounts" off — sets `UIScreen.main.isCaptured` listener (via SwiftUI `onReceive`) and hides amounts if screen recording is active. (Best-effort; iOS allows screen capture at user discretion.)

## Compliance notes (advisory, non-binding)

This section documents **what a real shipping app would need** — FinVault demonstrates structure, not certifies compliance.

### RBI / NPCI

- **Data storage**: UPI app guidelines require payments data stored in India. FinVault stores locally only; no off-device persistence in demo. Real: backend must be India-hosted.
- **UPI UX**: NPCI prescribes payee-name-before-PIN entry, single PIN attempt per tap, mandatory success/failure reference number. FinVault shows payee-before-biometric; reference number shown on success screen.
- **Session security**: No cached credentials; biometric every foreground — already enforced.
- **Autopay (e-mandate)**: NPCI mandates clear disclosure of amount, frequency, duration. Mandate creation screen must surface all three.

### SEBI (wealth)

- Wealth tab is **read-only tracker**. No buy/sell execution. All "Invest" / "Buy more" CTAs deep-link to external apps or show "Coming soon" (mocked). Disclaimer footer on portfolio screens: *"Values shown are for tracking only. FinVault does not execute trades."*
- Mutual fund NAVs + stock prices marked with "Prices may be delayed".

### DPDP Act 2023 (data protection)

- Profile → Privacy screen exposes: data export (mocked), data deletion (mocked), purpose of data collection (copy block).
- Consent screens for "Link EPF / NPS / Demat" explicitly list what is being imported and for how long (mocked consent UX).
- No PII in logs (`privacy: .sensitive`).

### Accessibility (RPWD Act, WCAG 2.2 AA)

- Dynamic Type, VoiceOver, colour-independent signalling — see [02-ux-design-system.md](02-ux-design-system.md).

### What MVP does **not** do

- Real e-KYC verification (PAN / Aadhaar / Digilocker)
- Real NPCI / BBPS / UPI switch
- Audit log export to PDF or CSV
- Jailbreak / root detection (deliberately not shipped — false positive risk; noted in original REQUIREMENTS.md)
- Server-side App Attest verification
- Regulatory filing templates

## Error model extension

Extend `VaultError` with additive nested enums. Existing ones stay.

```swift
enum VaultError: LocalizedError {
    // existing:
    case biometric(BiometricFailure)
    case keychain(KeychainFailure)
    case crypto(CryptoFailure)
    case attestation(AttestationFailure)
    case network(NetworkFailure)
    case validation(ValidationFailure)
    case transfer(TransferFailure)

    // new:
    case upi(UPIFailure)
    case bill(BillFailure)
    case recharge(RechargeFailure)
    case travel(TravelFailure)
    case portfolio(PortfolioFailure)
    case kyc(KYCFailure)
    case camera(CameraFailure)   // for QR scanner
}
```

Each new enum has `userMessage: String` and `technicalReason: String` following the existing pattern.

Examples:

```swift
enum UPIFailure {
    case invalidVPA
    case payeeNotResolvable
    case insufficientBalance
    case dailyLimitExceeded
    case qrPayloadInvalid
    case qrPayloadExpired
}

enum CameraFailure {
    case permissionDenied
    case noCameraAvailable      // simulator
    case qrNotRecognized
    case captureSessionFailed
}
```

## Logger subsystem usage (unchanged, but applied to new surfaces)

| Logger | Where |
|---|---|
| `.security` | Every biometric prompt, key rotation, App Attest call, pinning decision, lockout |
| `.data` | Repository fetch/write boundaries; audit log writes |
| `.network` | URLSession request/response; pinning success/failure (`privacy: .public`); never body |
| `.ui` | Coordinator route transitions; tab switches (`privacy: .public`) |
| `.app` | Lifecycle events (launch, background, foreground, logout) |

**Rule**: log at boundaries, not inside loops. PII / amounts / tokens are `privacy: .sensitive`.

## Testing obligations (security-specific)

See [05-testing-strategy.md](05-testing-strategy.md) for the full matrix. Security-specific minimums:

- Existing `KeychainService`, `CryptoService`, `CertificatePinningValidator` tests pass unchanged.
- New unit tests: at least one per new `VaultError.*Failure` with expected user message.
- UI test: QR permission denied shows correct state and settings deep-link.
- UI test: attempting a sensitive flow without biometric enrolled shows the correct `.lockout` / error state.
- ≥ 70% coverage on security layer (unchanged target).

## Open questions

1. Global "Hide amounts" — should it default to ON for fresh installs or OFF? (Default: OFF for demo visibility; note in onboarding.)
2. Include jailbreak heuristic detection as a stretch goal? (Default: no — original decision stands.)
3. Add a "Secure mode" toggle that forces biometric on every tab switch? (Default: no — too aggressive; re-auth on foreground is enough.)
4. Large-amount OTP threshold — fixed at ₹50,000 or user-configurable? (Default: user-configurable in Profile → Payments; MVP ships default only.)
