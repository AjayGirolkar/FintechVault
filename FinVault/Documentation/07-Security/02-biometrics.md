---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Biometric Authentication

> **TL;DR** — `BiometricAuthenticator` wraps `LAContext` behind a `BiometricAuthenticating` protocol. It exposes `availability()` (Face ID / Touch ID / notEnrolled / lockedOut), `authenticate(reason:)` (async, throws `VaultError`), and a custom lockout layer: 3 failed attempts triggers a 30-second app-level lockout stored in Keychain. `StubBiometricAuthenticator` handles `.alwaysSucceed` / `.alwaysFail` modes for UI tests and previews. The policy used is `.deviceOwnerAuthenticationWithBiometrics` — no passcode fallback via LA (passcode fallback is handled by the Keychain `SecAccessControl` layer, not here).

## Concept

`LocalAuthentication` (`LAContext`) provides OS-level biometric evaluation. A single `evaluatePolicy` call triggers Face ID / Touch ID UI and returns `true` or throws `LAError`. The framework does not persist attempt history — apps that need custom lockout must track it themselves.

## Why it matters

- **Gating on sensitive operations.** Every money-moving and sensitive-read use case gates on `biometricAuthenticator.authenticate(reason:)`. Without this layer, any caller can invoke `applyTransfer` without user confirmation.
- **Custom lockout.** iOS will eventually lock out Face ID system-wide, but FinVault's app-level lockout (3 attempts, 30s) triggers earlier and shows a clearer in-app message.
- **Stub mode for dev/test.** UI tests cannot interact with real biometric prompts. `StubBiometricAuthenticator` bypasses the LA stack entirely.

## In FinVault

### `BiometricAvailability` enum

```swift
enum BiometricAvailability: Sendable, Equatable {
    case available(LABiometryType)   // .faceID, .touchID, .opticID
    case notEnrolled
    case notAvailable
    case lockedOut
}
```

(See [BiometricAuthenticator.swift:20-25](../../FinVault/FinVault/Data/Security/BiometricAuthenticator.swift#L20-L25).) Associated value preserves the hardware type so UI can show "Face ID" vs "Touch ID" copy. Consumed by `UnlockViewModel` and the lock screen.

### Availability check

```swift
func availability() -> BiometricAvailability {
    let context = contextProvider.makeContext()
    var nsError: NSError?
    let canEvaluate = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &nsError)
    if canEvaluate { return .available(context.biometryType) }
    switch error.code {
    case LAError.biometryNotEnrolled.rawValue: return .notEnrolled
    case LAError.biometryLockout.rawValue:      return .lockedOut
    default:                                     return .notAvailable
    }
}
```

(See [BiometricAuthenticator.swift:52-65](../../FinVault/FinVault/Data/Security/BiometricAuthenticator.swift#L52-L65).) `makeContext()` creates a fresh `LAContext` each time — avoids reusing a context whose policy evaluation state is stale. The error pointer pattern is the correct API (not throws).

### `authenticate(reason:)` — main gate

```swift
func authenticate(reason: String) async throws {
    if try lockoutRemaining() > 0 { throw VaultError.biometric(.lockedOut) }
    let context = contextProvider.makeContext()
    do {
        _ = try await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason)
        try resetAttempts()
    } catch let error as LAError {
        try handleLAError(error)
    } catch {
        throw VaultError.biometric(.unknown(code: (error as NSError).code))
    }
}
```

(See [BiometricAuthenticator.swift:67-81](../../FinVault/FinVault/Data/Security/BiometricAuthenticator.swift#L67-L81).) App-level lockout checked **first** — if locked out, never calls LA. On success: resets attempt counter. On `LAError`: increments attempt counter (may trigger lockout) then maps to `VaultError`.

### Custom lockout layer

```swift
private static let maxAttempts:      Int          = 3
private static let lockoutDuration:  TimeInterval = 30   // seconds
private static let attemptCounterKey = "biometric.attemptCount"
private static let lockoutUntilKey   = "biometric.lockoutUntil"
```

(See [BiometricAuthenticator.swift:37-40](../../FinVault/FinVault/Data/Security/BiometricAuthenticator.swift#L37-L40).)

State flow:

```
authenticate() called
    └─ lockoutRemaining() > 0? → throw .lockedOut (no LA call)
    └─ evaluatePolicy fails
        └─ recordFailedAttempt()
            └─ count >= 3 → write lockoutUntil = now + 30s to Keychain
    └─ evaluatePolicy succeeds
        └─ resetAttempts() → remove both Keychain keys
```

Attempt counter: `Int32` in big-endian bytes. Lockout timestamp: `TimeInterval` (Double) raw bytes. Both stored under `.whenPasscodeSetThisDeviceOnly` — survive across app launches, reset if passcode removed.

### `LAContextProviding` abstraction

```swift
protocol LAContextProviding: Sendable {
    func makeContext() -> LAContextEvaluating
}
protocol LAContextEvaluating: AnyObject {
    var biometryType: LABiometryType { get }
    func canEvaluatePolicy(_ policy: LAPolicy, error: NSErrorPointer) -> Bool
    func evaluatePolicy(_ policy: LAPolicy, localizedReason: String) async throws -> Bool
}
extension LAContext: LAContextEvaluating {}
```

(See [BiometricAuthenticator.swift:4-14](../../FinVault/FinVault/Data/Security/BiometricAuthenticator.swift#L4-L14).) Double-protocol design: `LAContextProviding` produces contexts (factory), `LAContextEvaluating` defines the testable surface of `LAContext`. Tests can inject a fake `LAContextProviding` that returns a mock evaluator without touching real biometrics.

### Stub

```swift
struct StubBiometricAuthenticator: BiometricAuthenticating {
    enum Mode: Sendable { case alwaysSucceed; case alwaysFail(VaultError) }
    let mode: Mode
    func availability() -> BiometricAvailability { .available(.faceID) }
    func authenticate(reason: String) async throws {
        switch mode {
        case .alwaysSucceed:         return
        case .alwaysFail(let error): throw error
        }
    }
    func recordFailedAttempt() throws -> Int { 0 }
    func resetAttempts() throws {}
    func lockoutRemaining() throws -> TimeInterval { 0 }
}
```

(See [StubBiometricAuthenticator.swift:4-24](../../FinVault/FinVault/Data/Security/StubBiometricAuthenticator.swift#L4-L24).) Always reports `.available(.faceID)`. Both `recordFailedAttempt` and `lockoutRemaining` are no-ops — stub never enters lockout state.

### Launch-arg wiring (AppContainer)

| Launch arg | `AppContainer` wires |
|---|---|
| `-fakeBiometricSuccess` | `StubBiometricAuthenticator(mode: .alwaysSucceed)` |
| `-fakeBiometricFailure` | `StubBiometricAuthenticator(mode: .alwaysFail(VaultError.biometric(.authenticationFailed)))` |
| (default) | `BiometricAuthenticator(keychain: keychainService)` |

### Policy choice

`evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, ...)` — biometric only. If Face ID fails, LA does **not** offer a passcode fallback via this policy. Use `.deviceOwnerAuthentication` (includes passcode) for that. The current choice is intentional: money-moving operations require biometric specifically, not just "some credential". Passcode fallback is available at the Keychain layer (`.biometryCurrentSet + .or + .devicePasscode`) for key access, not at the LA layer.

### Error → VaultError mapping

| `LAError.Code` | `VaultError.Biometric` |
|---|---|
| `.authenticationFailed` | `.authenticationFailed` |
| `.userCancel`, `.userFallback` | `.userCancelled` |
| `.biometryNotAvailable` | `.notAvailable` |
| `.biometryNotEnrolled` | `.notEnrolled` |
| `.biometryLockout` | `.lockedOut` |
| `.systemCancel` | `.systemCancel` |
| other | `.unknown(code:)` |

(See [BiometricAuthenticator.swift:115-127](../../FinVault/FinVault/Data/Security/BiometricAuthenticator.swift#L115-L127).) `.userFallback` maps to `.userCancelled` — FinVault does not offer a passcode fallback UI path, so a user tapping "Use Passcode" in LA is treated as a cancel.

## Best practices observed

- **`LAContextProviding` factory** — fresh context per call, avoids stale evaluation state.
- **App-level lockout in Keychain** — survives app kills; LA system lockout is a last resort.
- **`Sendable` protocol** — `BiometricAuthenticating: Sendable` enables injection into actor-isolated use cases.
- **Lockout check before LA call** — avoids unneeded LA evaluation when already locked out.
- **`resetAttempts()` on success** — clean counter state after successful auth.

## Pitfalls

- **No biometric enrollment change detection.** If the user re-enrolls Face ID (adds a new finger, or resets Face ID), `.biometryCurrentSet` Keychain items are invalidated — but `BiometricAuthenticator` does not detect this and surface a re-auth/re-setup flow. The app would surface a Keychain `authFailed` error for the crypto key read, which would need to be caught and handled as an enrollment-change scenario.
- **30-second lockout is very short.** Real fintech apps use 5-minute lockouts or progressive delays. The 30-second window limits brute-force deterrence.
- **3-attempt lockout counter not synchronized with LA system lockout.** LA will lock the biometric at 5 failures independently. The app lock (3 attempts) fires earlier but independently — two separate counters the user has to exhaust.
- **`_ = try? recordFailedAttempt()` in `handleLAError`.** If the Keychain write fails (e.g., device locked), the failure is silently swallowed. The attempt counter may not increment.
- **No tests for `BiometricAuthenticator`.** The LA stack cannot be injected in the current test target setup (no fake `LAContextProviding` wired to tests). Only `StubBiometricAuthenticator` is tested indirectly via use-case tests.

## TODO

- P1 — Add unit tests for `BiometricAuthenticator` by injecting a fake `LAContextProviding` that returns a controllable `LAContextEvaluating` mock. Test: lockout fires at attempt 3, lockout expires after 30s, reset clears counter.
- P1 — Surface enrollment-change detection: catch `.keychain(.authFailed)` on crypto key read, interpret as biometric set changed, guide user through re-authentication flow.
- P2 — Consider progressive lockout (30s → 60s → 5min) instead of flat 30s.
- P2 — Add `BiometricAvailability.lockedOut(remaining: TimeInterval)` associated value so UI can show a countdown.

## See also

- [01-keychain.md](./01-keychain.md) — Keychain stores lockout state.
- [05-Domain-Layer/03-use-cases.md](../05-Domain-Layer/03-use-cases.md) — which use cases gate on biometric.
- [03-app-attest.md](./03-app-attest.md) — second security gate used with biometric in money-moving ops.
- ROADMAP P0 #39, #40 — Recharge/RequestMoney/RotateKey missing biometric gates.
