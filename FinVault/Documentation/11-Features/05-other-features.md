---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Other Features — Splash, Onboarding, Unlock, Dashboard, Settings, Accounts

> **TL;DR** — This doc covers the six supporting features that are production-present but don't have dedicated docs: `Splash` (600ms gate), `Onboarding` (first-run carousel), `Unlock` (biometric re-auth gate), `Dashboard` (home snapshot), `Settings` (security panel + audit export), and `AccountsTab` (accounts, cards, mandates, bills, statements).

---

## Splash

**Files:** `Features/Splash/SplashView.swift`

```swift
struct SplashView: View {
    let onReady: () -> Void
    // .task { await Task.sleep(.milliseconds(600)); onReady() }
}
```

- Gradient background (`accentColor → accentColor.opacity(0.55)`).
- `lock.shield.fill` icon (SF Symbols), "FinVault" title, tagline.
- Fixed 600ms delay, then fires `onReady()` → app moves to auth or unlock gate.
- `accessibilityIdentifier("splash.view")` — usable in UI tests.
- No ViewModel; no state. Stateless fire-and-forget.

**Gaps:** Delay is fixed — doesn't wait for any async resource load. On slow devices, the first screen after splash may have an empty state. Consider coupling `onReady()` to a minimum data prefetch.

---

## Onboarding

**Files:** `Features/Onboarding/OnboardingView.swift`, `OnboardingViewModel.swift`

First-run carousel shown once (preference tracked via `UserPreferences`). `OnboardingViewModel` tracks current page index and exposes `isComplete`.

**Gaps:** No deep-link skip (testers must tap through). No UI test hook to mark onboarding complete programmatically.

---

## Unlock

**Files:** `Features/Unlock/UnlockView.swift`, `UnlockViewModel.swift`

Gates re-entry when the app returns from background (via scene-phase gate in root coordinator).

### `UnlockViewModel`

`@Observable @MainActor final class UnlockViewModel`

- Injects `any UnlockUseCasing` — `MockUnlockUseCase` in current container.
- `onAppear()` → `availability = useCase.availability()` — adapts UI to Face ID / Touch ID / Optic ID / notAvailable.
- `unlock()` → `useCase.unlock()` → `Haptics.success()` → `onUnlocked()`.
- `symbol`, `message`, `buttonLabel` computed from `BiometricAvailability`.
- `#if DEBUG mockUnlock()` — bypasses real auth for Simulator testing.

### `BiometricAvailability` → UI

| State | Symbol | Message |
|---|---|---|
| `.available(.faceID)` | `faceid` | "Use biometrics or your device passcode…" |
| `.available(.touchID)` | `touchid` | same |
| `.notEnrolled` | `lock.fill` | "Set up Face ID or Touch ID in Settings…" |
| `.lockedOut` | `lock.fill` | "Biometrics are locked. Use your device passcode." |
| `.notAvailable` | `lock.fill` | "This device can still use a passcode to unlock." |

**Gaps:** `UnlockViewModel` is not tested. `MockUnlockUseCase` always succeeds — lockout state untested.

---

## Dashboard

**Files:** `Features/Dashboard/DashboardView.swift`, `DashboardViewModel.swift`

Home tab's primary screen. `DashboardViewModel` calls `LoadDashboardUseCase` on appear — fetches accounts + net-worth history. Displays account balance cards and a time-series chart.

**Key gap:** `LoadDashboardUseCase` fetches `fetchAccounts()` then `netWorthHistory(days:)` sequentially (ROADMAP P2 #29). Should use `async let` fan-out.

---

## Settings

**Files:** `Features/Settings/SettingsView.swift`, `SettingsViewModel.swift`

Security and account management panel, accessible from the Profile tab.

### `SettingsViewModel`

`@Observable @MainActor final class SettingsViewModel`

Dependencies:
- `any UnlockUseCasing` — reads biometric availability.
- `any RotateKeyUseCasing` — triggers AES-GCM key rotation.
- `any AuditLogRepositorying` — loads last 20 audit events.
- `any AppAttestServicing` — fetches current attestation status.
- `onLogout: () -> Void` — fires logout callback.

State enum: `.loading` / `.loaded(biometry:audit:attestation:)` / `.error(VaultError)`

### `onAppear()` — parallel reads

```swift
let availability  = unlock.availability()
let events        = try await auditLog.recent(limit: 20)
let attestation   = await appAttest.prepare()
state = .loaded(biometry: availability, audit: events, attestation: attestation)
```

Note: `auditLog.recent` and `appAttest.prepare()` are called sequentially, not with `async let`. Minor fan-out opportunity.

### `rotate()`

Calls `rotateKey.execute()` → sets `rotationMessage` → refreshes via `onAppear()`. `RotateKeyUseCase` rotates AES key with no biometric re-auth (ROADMAP P0 #40).

### `exportAudit()`

Builds a CSV (`timestamp,kind,outcome,detail`) of the 20 audit events and writes to `FileManager.temporaryDirectory`. Returns a `URL` for `ShareSheet`.

**Gap:** `AuditEvent.detail` is plaintext `String?`. The exported CSV may contain raw UPI IDs, account suffixes, or other PII. No redaction or encryption before export (ROADMAP P1 #58).

### `logout()`

Calls `onLogout()` — root coordinator clears session and shows auth screen.

---

## AccountsTab

**Files:** `Features/AccountsTab/` (21 files)

Rich sub-feature with multiple views all backed by individual ViewModels:

| View | Content |
|---|---|
| `AccountsTabView` | List of user's accounts |
| `AccountDetailView` | Single account: balance, transactions, actions |
| `CardDetailView` | Card info, limits, freeze/unfreeze |
| `StatementsListView` / `StatementDetailView` | Monthly statements |
| `MandatesListView` / `MandateDetailView` | Auto-debit mandates |
| `AutopayCreateView` | Create new autopay mandate |
| `BillManagementView` / `SavedBillDetailView` | Saved billers |

`AccountsTabCoordinator` drives navigation via `AccountsRoute` enum. Each sub-view has a dedicated ViewModel.

**Gap:** AccountsTab has the largest file count in Features but zero unit tests. ViewModels are complex (mandate lifecycle, statement pagination stubs) and high-value to test.

---

## Common observations across features

| Pattern | Observation |
|---|---|
| `@Observable @MainActor final class *ViewModel` | Consistent across all features. |
| `Haptics.success()` / `Haptics.error()` | Used in all VMs with user-triggered outcomes. |
| `defer { isXxx = false }` | Prevents stuck loading state on early return or throw. |
| `#if DEBUG mockXxx()` methods | Present in `UnlockViewModel`; useful test escape hatch. |

## TODO

- [ ] `UnlockViewModelTests` — inject `MockUnlockUseCase(throwsOnUnlock: .biometric(.lockedOut))`; assert `.lockedOut` state.
- [ ] `SettingsViewModelTests` — inject mock audit log and rotate key use case; assert rotate message set.
- [ ] Remove PII from `exportAudit()` — redact `detail` field before CSV write.
- [ ] Add `accessibilityIdentifier` to Unlock, Settings, and AccountDetail views for UI test coverage.
- [ ] `async let` fan-out in `SettingsViewModel.onAppear()` for parallel load.
- [ ] Onboarding: add launch-arg `-skipOnboarding` for UI test runs.

## See also

- [07-Security/02-biometrics.md](../07-Security/02-biometrics.md) — `BiometricAvailability` enum used by Unlock.
- [07-Security/04-cryptokit.md](../07-Security/04-cryptokit.md) — `CryptoService.rotateKey()` called by Settings.
- [07-Security/06-audit-log.md](../07-Security/06-audit-log.md) — audit events displayed + exported in Settings.
- [05-Domain-Layer/03-use-cases.md](../05-Domain-Layer/03-use-cases.md) — `UnlockUseCase`, `RotateKeyUseCase`.
