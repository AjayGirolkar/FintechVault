---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Transfer Flow

> **TL;DR** — Transfer is a 4-step sheet flow: **Form → OTP → Confirm → Success**. `TransferCoordinator` owns the `NavigationStack` path and creates each step's ViewModel on demand. OTP is generated and verified locally by `OTPUseCase` — **no server round-trip**. Confirm calls `SubmitTransferUseCase.execute()` directly — **no biometric gate**. This is the only money-movement flow without attestation or biometric re-auth before submission.

## Entry point

Transfer is presented as a modal sheet. `TransferContainerView` wraps a `NavigationStack(path: $coordinator.path)` and is the sheet's root:

```swift
TransferContainerView(coordinator: TransferCoordinator(container: container, onDismiss: { ... }))
```

## Steps and ViewModels

```
Sheet: TransferContainerView
└── NavigationStack (path driven by TransferCoordinator)
    ├── [root] TransferFormView          ← TransferFormViewModel
    ├── [.otp] TransferOTPView           ← TransferOTPViewModel
    ├── [.confirm] TransferConfirmView   ← TransferConfirmViewModel
    └── [.success(receipt)] TransferSuccessView
```

## `TransferCoordinator`

`@Observable @MainActor final class TransferCoordinator`

```swift
var path: [TransferRoute] = []
let formViewModel: TransferFormViewModel   // created in init
var otpViewModel: TransferOTPViewModel?    // created in goToOTP()
var confirmViewModel: TransferConfirmViewModel?  // created in goToConfirm()
```

Navigation chain:
1. `formViewModel.onNext` → `goToOTP()` — builds `TransferRequest` from form, creates OTP VM.
2. `otpViewModel.onVerified` → `goToConfirm(request:)` — creates confirm VM with pre-built request.
3. `confirmViewModel.onSucceeded` → `goToSuccess(receipt:)` — appends `.success(receipt)`.
4. `finish()` → calls `onDismiss()` — sheet dismissed.

## Step 1 — Form (`TransferFormViewModel`)

- Loads accounts via `LoadDashboardUseCase` on appear.
- User selects source account, destination account, enters amount + note.
- `builtRequest() -> TransferRequest?` validates and assembles the request.
- On Next: fires `onNext` closure → `coordinator.goToOTP()`.

## Step 2 — OTP (`TransferOTPViewModel`)

OTP is entirely **local** — no SMS, no server:

```swift
init(otp: any OTPUseCasing) {
    let challenge = otp.issue()   // generates code + expiry locally
    self.challenge = challenge
}
```

- `hintCode` exposes the OTP code to the UI (visible hint for demo purposes — must be removed in production).
- `verify()` calls `otp.verify(entered: entered, against: challenge)` — pure synchronous check.
- `resend()` calls `otp.issue()` again — new code, new expiry.
- On success: haptic + `onVerified?()` → coordinator navigates to Confirm.
- On failure: `VaultError` set; haptic.

## Step 3 — Confirm (`TransferConfirmViewModel`)

```swift
func submitTransfer() async {
    state = .submitting
    let receipt = try await submit.execute(request)   // SubmitTransferUseCase
    Haptics.success()
    onSucceeded?(receipt)
}
```

- `submit` is `any SubmitTransferUseCasing` — currently `MockSubmitTransferUseCase` in demo.
- State enum: `.ready` / `.submitting` / `.error(VaultError)`.
- No biometric re-auth before `execute`.
- No App Attest assertion before `execute`.

## Step 4 — Success (`TransferSuccessView`)

- Receives `TransferReceipt` from coordinator.
- Shows amount, counterparty, reference ID.
- "Done" button calls `coordinator.finish()` → sheet dismissed.

## `TransferRoute`

```swift
enum TransferRoute: Hashable {
    case otp
    case confirm
    case success(TransferReceipt)
}
```

`success` carries `TransferReceipt` as associated value — passed through the `NavigationStack` path.

## Gaps

### 1. OTP is local-only — no server verification (P0 before real money)

`OTPUseCase.issue()` generates a TOTP-style code locally. There is no server-issued challenge, no SMS, no Firebase Phone Auth used here. Anyone who can read the hint code or step through in a debugger can bypass OTP.

**Fix:** Replace `OTPUseCase` with a real SMS/Firebase OTP flow for money-movement transfers.

### 2. OTP hint code visible in UI (P0)

`hintCode` is exposed as a `var` on `TransferOTPViewModel` and displayed in `TransferOTPView` for demo. This must be removed (not just hidden) before any production build.

### 3. No biometric gate before Confirm submit (P0)

`TransferConfirmViewModel.submitTransfer()` calls `submit.execute(request)` without prompting for biometrics. `PayViaUPIUseCase` and `PayBillUseCase` both gate on App Attest. Transfer does not.

**Fix:** Add `biometricAuthenticator.authenticate(reason: "Authorize transfer")` before `submit.execute(request)` — same pattern as UPI use case.

### 4. `SubmitTransferUseCase` is mock — no audit log entry (P0)

`MockSubmitTransferUseCase.execute` returns a fixture receipt. A real impl must call `auditLogRepository.append(.transfer(...))` and call into `SecureStoreActor.applyTransfer`.

### 5. No cancellation check between OTP and Confirm (P2)

If the user cancels the sheet between OTP verification and submit, the in-flight `submitTransfer()` Task continues. Add `Task.checkCancellation()` at entry.

## TODO

- [ ] Replace `OTPUseCase` in Transfer with server-issued OTP (Firebase Phone Auth or backend endpoint).
- [ ] Remove `hintCode` from `TransferOTPViewModel` and `TransferOTPView`.
- [ ] Add `biometricAuthenticator.authenticate(reason:)` inside `submitTransfer()` before `execute`.
- [ ] Add `Task.checkCancellation()` in `submitTransfer()`.
- [ ] Implement `SubmitTransferUseCase` real impl: `SecureStoreActor.applyTransfer` + audit log.
- [ ] Add `TransferOTPViewModelTests` and `TransferConfirmViewModelTests`.

## See also

- [05-Domain-Layer/03-use-cases.md](../05-Domain-Layer/03-use-cases.md) — `SubmitTransferUseCase`, `OTPUseCase`.
- [07-Security/02-biometrics.md](../07-Security/02-biometrics.md) — biometric auth gate pattern.
- [07-Security/03-app-attest.md](../07-Security/03-app-attest.md) — App Attest assertion pattern for money-movement.
- [06-Data-Layer/02-secure-store-actor.md](../06-Data-Layer/02-secure-store-actor.md) — `applyTransfer` atomic accounting.
