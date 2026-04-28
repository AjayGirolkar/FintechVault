---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# OSLog Subsystems and Categories

> **TL;DR** — FinVault defines five shared `Logger` categories via `Logger+Subsystems.swift`: `app`, `security`, `network`, `data`, `ui`. All share subsystem `com.ajaygirolkar.fintechvault`. A sixth `payment` category exists only as an inline literal inside `RazorpayManager` and `PaymentViewModel` — it is **not** in the shared extension. Privacy labels are mostly correct: sensitive identifiers use `.private`, error messages use `.public`.

## Subsystem definition

```swift
// Shared/Logger+Subsystems.swift
extension Logger {
    private static let subsystem = "com.ajaygirolkar.fintechvault"

    static let app      = Logger(subsystem: subsystem, category: "app")
    static let security = Logger(subsystem: subsystem, category: "security")
    static let network  = Logger(subsystem: subsystem, category: "network")
    static let data     = Logger(subsystem: subsystem, category: "data")
    static let ui       = Logger(subsystem: subsystem, category: "ui")
}
```

## Category inventory

| Category | Where used | Sample calls |
|---|---|---|
| `app` | `AuthSessionStore` — user login/logout events | `Logger.app.info("AuthSessionStore updated user: \(email, privacy: .private)")` |
| `security` | Security primitives — Keychain, Biometrics, Attest | (defined; call sites TBD) |
| `network` | Networking layer — URLSession, retry | (defined; call sites TBD) |
| `data` | Data layer — repo reads/writes | (defined; call sites TBD) |
| `ui` | UI layer — view lifecycle events | (defined; call sites TBD) |
| `payment` *(inline)* | `RazorpayManager`, `PaymentViewModel` | `Logger(subsystem: "com.ajaygirolkar.fintechvault", category: "payment")` — created outside the shared extension |

## Privacy label usage

OSLog requires explicit privacy annotations when a string interpolation could contain PII. FinVault's approach:

| Pattern | Label | Examples |
|---|---|---|
| User email, payment ID, order ID | `.private` | `"\(email, privacy: .private)"`, `"\(payment_id, privacy: .private)"` |
| Error descriptions visible in log viewers | `.public` | `"\(description, privacy: .public)"` in `onPaymentError` |
| Razorpay key prefix (first 12 chars) | default (private) | `"\(keyId.prefix(12))..."` — redacted in production logs |

### Payment logger privacy detail

`RazorpayManager`:
```swift
Self.logger.info("Launching Razorpay checkout for order: \(order.id, privacy: .private)")
Self.logger.info("Razorpay payment success: \(payment_id, privacy: .private)")
Self.logger.error("Razorpay error \(code): \(description, privacy: .public)")
```

Acceptable: `order.id` and `payment_id` are `.private` (correct — PII adjacent). Error `description` is `.public` which is appropriate if Razorpay SDK error strings do not contain raw card/UPI data.

## Gaps

### 1. `payment` category not in shared extension

`RazorpayManager` and `PaymentViewModel` each call `Logger(subsystem: ..., category: "payment")` inline. If the subsystem string drifts, Console.app filter breaks.

**Fix:** Add `static let payment = Logger(subsystem: subsystem, category: "payment")` to `Logger+Subsystems.swift` and replace both inline literals.

### 2. `security`, `network`, `data`, `ui` categories are defined but sparsely called

These four loggers exist in the extension but have few or no active call sites in the current codebase (call sites checked: zero for `Logger.network`, `Logger.data`, `Logger.ui`; `Logger.security` not observed in any feature file). The categories exist but add no observability today.

### 3. No OSLog signpost instrumentation

`os.signpost` (`OSSignposter`) for performance measurement is absent. Critical hot paths with no instrumentation:

- `LoadDashboardUseCase` (multi-fetch)
- `SubmitTransferUseCase` (OTP → biometric → transfer → audit)
- `CryptoService.seal/open` (called per transfer leg)

### 4. No structured log schema

Log calls use freeform strings. A structured approach (`Logger.info("event", metadata: ...)`) would enable server-side log aggregation if MetricKit or a crash reporter is wired later.

## How to query in Console.app

```
subsystem:com.ajaygirolkar.fintechvault
subsystem:com.ajaygirolkar.fintechvault category:payment
subsystem:com.ajaygirolkar.fintechvault category:security
```

In Xcode: **Debug › Attach to Process** → Simulator → run → open Console.app and filter by subsystem.

## TODO

- [ ] Add `static let payment` to `Logger+Subsystems.swift`; remove inline `Logger(...)` literals from `RazorpayManager` and `PaymentViewModel`.
- [ ] Add `Logger.security.info(...)` calls in `KeychainService.set/get/remove` and `BiometricAuthenticator.authenticate`.
- [ ] Add `Logger.network.info(...)` in `PinnedURLSessionDelegate` and `RetryPolicy`.
- [ ] Add `OSSignposter` spans around `LoadDashboardUseCase` and `SubmitTransferUseCase`.
- [ ] Verify Razorpay error description never contains raw card/UPI data before keeping `.public` label.

## See also

- [Shared/Logger+Subsystems.swift](../../FinVault/Shared/Logger+Subsystems.swift)
- [07-Security/06-audit-log.md](../07-Security/06-audit-log.md) — business-level audit trail (separate from OSLog).
- [08-Networking/01-pinned-url-session.md](../08-Networking/01-pinned-url-session.md) — where `Logger.network` should be used.
