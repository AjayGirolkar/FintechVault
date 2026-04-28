---
status: stable
last-updated: 2026-04-27
covers: 848a2ce
---

# Error Handling

> **TL;DR** — One typed error tree, `VaultError`, with 13 failure-domain cases. Every domain has its own `*Failure` enum exposing both a user message and a technical reason. Use cases throw `VaultError` directly. Adapters at the boundary map Apple framework errors (`LAError`, Keychain `OSStatus`, `URLError`) into the corresponding `VaultError` case. Nothing in the codebase uses `Result<T, E>` — `async throws` makes typed errors ergonomic.

## Concept

A typed-error tree is a single root error with one case per failure domain, where each domain is itself an enum of recoverable conditions:

```
VaultError
├── biometric(BiometricFailure)
├── keychain(KeychainFailure)
├── crypto(CryptoFailure)
├── attestation(AttestationFailure)
├── network(NetworkFailure)
├── validation(ValidationFailure)
├── transfer(TransferFailure)
├── wealth(WealthFailure)
├── accounts(AccountsFailure)
├── payment(PaymentFailure)
├── bill(BillFailure)
├── recharge(RechargeFailure)
└── travel(TravelFailure)
```

Each leaf case carries the minimum data needed to render a user message — never raw framework errors, never `Error` boxes, never `String` blobs.

## Why it matters

- **Exhaustive switching at presentation layer.** A view that displays errors switches on `VaultError` and the Swift compiler refuses to compile if a new domain is added without UI handling.
- **No NSError leakage.** Apple frameworks throw rich, system-localized strings that may surface internal codes. The mapping layer scrubs these and substitutes a deliberately worded string per case (`BiometricFailure.userMessage`).
- **Safe to log technical reason, redact user message.** `failureReason` carries the Apple framework code (`"LAError code 12"`, `"errSecInteractionNotAllowed"`) which is fine for `OSLog` `.private`. `userMessage` is what the UI shows.
- **Equatable for tests.** `VaultError: Equatable` — tests assert `XCTAssertEqual(error, .validation(.amountExceedsBalance))` without string matching.

## In FinVault

### The root enum

```swift
enum VaultError: LocalizedError, Equatable {
    case biometric(BiometricFailure)
    case keychain(KeychainFailure)
    case crypto(CryptoFailure)
    case attestation(AttestationFailure)
    case network(NetworkFailure)
    case validation(ValidationFailure)
    case transfer(TransferFailure)
    …
}
```

Defined in [`VaultError.swift`](../../FinVault/FinVault/Domain/Errors/VaultError.swift). Both `errorDescription` (user-facing) and `failureReason` (technical) dispatch to the per-domain enum.

### A representative leaf

```swift
enum BiometricFailure: Equatable {
    case notAvailable
    case notEnrolled
    case lockedOut
    case userCancelled
    case authenticationFailed
    case systemCancel
    case unknown(code: Int)

    var userMessage: String { … }
    var technicalReason: String { … }
}
```

Each leaf is hand-written — no auto-generation. The cost of doing this once per domain is paid back the first time you need to localize, change copy, or add a new variant.

### Boundary adapters do the mapping

Apple framework errors enter at three boundaries:

1. **Biometrics** — [`BiometricAuthenticator`](../../FinVault/FinVault/Data/Security/BiometricAuthenticator.swift) catches `LAError` and switches on `.code` into `BiometricFailure`.
2. **Keychain** — [`KeychainService`](../../FinVault/FinVault/Data/Security/KeychainService.swift) inspects `OSStatus` and maps to `KeychainFailure`.
3. **Networking** — [`PinnedURLSessionDelegate`](../../FinVault/FinVault/Data/Networking/PinnedURLSessionDelegate.swift) and request callsites translate `URLError.Code` and HTTP status into `NetworkFailure`.

Inside the Domain layer (use cases, repositories), all thrown errors are already `VaultError`. Use cases never see `LAError` or `OSStatus`.

### Use cases throw, never return Result

```swift
func execute(_ request: TransferRequest) async throws -> TransferReceipt {
    do {
        try await biometricAuthenticator.authenticate(reason: "Authorize this transfer")
    } catch {
        try? await auditLog.append(…)
        throw VaultError.transfer(.reauthRequired)
    }
    …
}
```

Note three patterns ([`SubmitTransferUseCase.swift:49-104`](../../FinVault/FinVault/Domain/UseCases/SubmitTransferUseCase.swift#L49-L104)):

- The biometric `catch` block re-throws as a domain error (`.transfer(.reauthRequired)`), losing the underlying `LAError` deliberately — the audit log record is the trail.
- The audit-log call uses `try?` because logging failure should not mask the original failure.
- Validation errors inside `validate(_:)` are thrown as `.validation(...)` cases, then re-caught at presentation.

### Presentation handling

ViewModels store the raw `VaultError`:

```swift
enum State: Equatable {
    case loading
    case loaded(HomeSnapshot)
    case error(VaultError)
}
```

(See [`HomeTabViewModel.swift:8-12`](../../FinVault/FinVault/Features/HomeTab/HomeTabViewModel.swift#L8-L12).) The view reads `state.errorDescription` for the message and may switch on the case to choose a recovery action (e.g. show "Settings" deep-link for `.biometric(.notEnrolled)`).

### Logging discipline

```swift
Logger.ui.error("Home snapshot failed: \(error.failureReason ?? "unknown", privacy: .private)")
```

`failureReason` (technical) goes to `OSLog`, marked `.private` so it is redacted from sysdiagnose unless a debug profile is installed. `errorDescription` (user-facing) is shown in the UI.

## Best practices observed

- **One root error per app**, not per layer. Mixing `DomainError` and `DataError` and `NetworkError` produces unsatisfying nested switches.
- **No `Error` box parameters.** `func handle(_ error: Error)` signatures defeat the type system. Use `VaultError`.
- **Map at the boundary, throw the domain type.** A caller in the Domain layer should never see `OSStatus`.
- **Both `userMessage` and `technicalReason`.** Never reuse one for the other — they have different audiences and different privacy classes.
- **Equatable** so tests can compare structurally.

## Pitfalls

- **Catch-all rethrowing.** A bare `catch` that wraps any thrown `Error` into `.validation(.unknown)` flattens distinguishable failures into noise. Prefer per-case mapping; reserve `.unknown` for genuinely unmapped paths.
- **Localizing in the enum.** `userMessage` is currently a hard-coded English string. Localization should pass through `String(localized:)` keyed off the case name — flagged in ROADMAP.
- **Crashing on unknowns.** `fatalError` in the default branch of a switch on `VaultError` will fire whenever a new case is added; always `default: return …` with a sensible fallback.
- **Logging `userMessage`.** It will already be sanitized for users — useless for debugging. Always log `failureReason`.

## TODO

- ROADMAP P1 — pipe `userMessage` strings through `String(localized:)` (no localization story today).
- Add a unit test that round-trips every `VaultError` case to ensure both `userMessage` and `technicalReason` are non-empty.

## See also

- [01-swift-essentials.md](./01-swift-essentials.md) — why `throws` over `Result`.
- [07-Security/](../07-Security/) (Session 5) — adapter mapping for biometrics, Keychain, crypto.
- [03-Concurrency/01-async-await.md](../03-Concurrency/01-async-await.md) — `try await` composition.
