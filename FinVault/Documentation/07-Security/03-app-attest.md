---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# App Attest

> **TL;DR** — `AppAttestService` wraps `DCAppAttestService` to cryptographically assert that requests originate from genuine, unmodified FinVault on real Apple hardware. Lifecycle: `prepare()` generates a key + attests it with Apple's servers; `assertion(for:)` signs each sensitive request. Critical gaps: (1) the challenge passed to `attestKey` is **locally generated** — a server-issued nonce is required for replay protection; (2) the call sites in money-moving use cases use `try?` so attestation failures are silently swallowed; (3) `StubAppAttestService` bypasses the entire flow in UI tests and preview mode; (4) no server-side verification path exists in FinVault today.

## Concept

App Attest is Apple's device-integrity attestation service (`DeviceCheck` framework). It provides two guarantees:

1. **Key attestation (`attestKey`)** — Apple's servers sign a statement that a specific public key was generated on a real, unmodified device running a legitimate copy of the app. This certificate is sent to your server for validation.
2. **Assertion (`generateAssertion`)** — for each subsequent request, the device signs a client-data hash with the attested private key. The server verifies the signature against the previously validated public key.

Together: the server knows the request came from a real device (not a jailbroken device or an emulator) running your app (not a repackaged APK).

## Why it matters

- **Prevents API abuse.** Without attestation, anyone can call your payment APIs with valid tokens obtained through MITM or credential stuffing.
- **Money-movement gating.** `PayViaUPIUseCase`, `PayBillUseCase` already gate on attestation before executing. The barrier should apply to all money-moving operations (gap for `RechargeUseCase`, `RequestMoneyUseCase` — ROADMAP P0 #39).
- **Replay protection** (when wired correctly). Server-issued challenges tied to specific operations prevent an attacker from replaying captured assertion bytes.

## In FinVault

### Protocol

```swift
protocol AppAttestServicing: Sendable {
    func prepare() async -> AttestationResult
    func assertion(for request: Data) async throws -> Data
}

enum AttestationResult: Sendable, Equatable {
    case attested
    case degraded(reason: String)
}
```

(See [AppAttestService.swift:5-12](../../FinVault/FinVault/Data/Security/AppAttestService.swift#L5-L12).) `prepare()` returns a result — it does not throw. If Apple's servers are unreachable or the device is unsupported, the app boots in **degraded** mode rather than failing closed.

### Lifecycle

```
AppContainer.init
  └─ attest.prepare() → .attested or .degraded

Per-operation (PayViaUPIUseCase, PayBillUseCase):
  └─ try? attest.assertion(for: requestHash)
```

**Step 1 — `prepare()`**

```swift
func prepare() async -> AttestationResult {
    guard service.isSupported else {
        return .degraded(reason: "DCAppAttestService.isSupported == false")
    }
    do {
        let keyID = try await existingOrNewKeyIdentifier()
        let challenge = makeChallenge()                           // ← local, not server-issued
        _ = try await service.attestKey(keyID, clientDataHash: challenge)
        return .attested
    } catch {
        return .degraded(reason: error.localizedDescription)
    }
}
```

(See [AppAttestService.swift:24-38](../../FinVault/FinVault/Data/Security/AppAttestService.swift#L24-L38).) The challenge passed to `attestKey` is a 32-byte `SecRandomCopyBytes` value generated locally. **This is the critical gap**: Apple's documentation requires the challenge to be a server-issued nonce. Without a server-issued challenge, a MITM can replay a captured attestation receipt to your server.

**Step 2 — `existingOrNewKeyIdentifier()`**

```swift
private func existingOrNewKeyIdentifier() async throws -> String {
    if let existing = try keychain.get("attest.keyId.v1", prompt: nil),
       let keyID = String(data: existing, encoding: .utf8) {
        return keyID
    }
    let keyID = try await service.generateKey()
    try keychain.set(keyID.data(using: .utf8)!, for: "attest.keyId.v1",
                     protection: .whenPasscodeSetThisDeviceOnly)
    return keyID
}
```

(See [AppAttestService.swift:52-63](../../FinVault/FinVault/Data/Security/AppAttestService.swift#L52-L63).) Key ID is a string, stored in Keychain under `.whenPasscodeSetThisDeviceOnly`. The private key itself never leaves the Secure Enclave; only its identifier is stored. Each new install (or Keychain wipe) generates a new key and must re-attest.

**Step 3 — `assertion(for:)` per request**

```swift
func assertion(for request: Data) async throws -> Data {
    guard service.isSupported else { throw VaultError.attestation(.unsupported) }
    let keyID = try await existingOrNewKeyIdentifier()
    return try await service.generateAssertion(keyID, clientDataHash: request)
}
```

(See [AppAttestService.swift:40-49](../../FinVault/FinVault/Data/Security/AppAttestService.swift#L40-L49).) `request` is passed as-is as `clientDataHash`. Call sites should pass `SHA256(nonce + requestBody)` — see gap below.

### Call sites — `try?` swallow

```swift
// PayViaUPIUseCase
try await biometricAuthenticator.authenticate(reason: "Confirm UPI payment")
try? await attest.assertion(for: Data(intent.upiID.utf8))  // ← silently ignored on failure
try await accountsRepository.applyTransfer(...)
```

Attestation failures (device unsupported, Secure Enclave error, network outage to Apple) do not block the payment. This is a **best-effort** posture — the app degrades gracefully but provides no security guarantee if attestation fails. A production fintech must either fail closed or route degraded requests to a stricter server-side risk scoring path.

### Stub

```swift
struct StubAppAttestService: AppAttestServicing {
    let result: AttestationResult
    init(result: AttestationResult = .degraded(reason: "stub")) { self.result = result }
    func prepare() async -> AttestationResult { result }
    func assertion(for request: Data) async throws -> Data { Data([0xAA]) }
}
```

(See [StubBiometricAuthenticator.swift:26-35](../../FinVault/FinVault/Data/Security/StubBiometricAuthenticator.swift#L26-L35).) Default stub returns `.degraded` — UI tests run in degraded mode. Call sites already tolerate degraded mode via `try?`.

### `isSupported` check

`DCAppAttestService.isSupported` returns `false` on Simulator, non-Apple hardware, and devices without Secure Enclave (iPhone 5s and earlier — not a concern today). The code handles this at both `prepare()` and `assertion(for:)`.

### No server-side verification

FinVault has no backend today. App Attest is half-implemented: device generates and stores the key, and signs requests. The other half (server receives the attestation receipt, validates with Apple, pins the public key, then verifies assertion signatures) is absent. Until a backend ships, App Attest assertions are computed but verified by no one.

## Best practices observed

- **Key ID persisted in Keychain** — survives launches without re-generating a new key (expensive: requires Apple network call).
- **`isSupported` guard** — graceful degraded mode for Simulator and unsupported devices.
- **Protocol abstraction** — `AppAttestServicing` enables stub injection for tests without simulator-incompatible `DCAppAttestService`.
- **Separate `prepare()` and `assertion()`** — attest once at launch; assert per operation.

## Pitfalls

- **Local challenge in `attestKey`** — should be a server-issued nonce. Current challenge is `SecRandomCopyBytes`, which the server cannot verify. ROADMAP P0 territory (server-verification stub, #4).
- **`try?` on every call site** — attestation silently passes even when the Secure Enclave fails. Not a safe production posture for money movement.
- **No server-side verification path** — assertions are generated but not verified. The security guarantee only materialises once a backend validates them.
- **`assertion(for: Data(intent.upiID.utf8))`** — the client data hash is not a proper challenge-bound hash. Should be `SHA256(serverNonce + canonicalRequestBytes)`.
- **No coverage in `FinVaultTests/`** — `DCAppAttestService.shared` cannot be mocked; only the protocol stub is testable. Need at least a unit test on `AppAttestService.makeChallenge()` producing 32 bytes.
- **`prepare()` called once at launch** — if re-attestation is needed (device trust event, key rollover), there is no trigger path to re-run `prepare()`.

## TODO

- ROADMAP P0 — Wire server-issued challenge into `prepare()`: `GET /attest/challenge` → store nonce → pass to `attestKey`.
- ROADMAP P0 — Wire server-side assertion verification: `POST /assert` includes `assertionData + clientDataHash`; server validates with Apple attestation certificate.
- ROADMAP P0 #39 — Add `try? attest.assertion(...)` gate to `RechargeUseCase` and `RequestMoneyUseCase`.
- P1 — Upgrade `try?` to `try` with explicit degraded-mode handling: either fail closed or route to risk scoring.
- P1 — Use `SHA256(serverNonce + canonicalRequest)` as `clientDataHash` in `assertion(for:)`.
- P2 — Add unit test asserting `makeChallenge()` returns 32 bytes.

## See also

- [02-biometrics.md](./02-biometrics.md) — the other security gate used alongside attestation.
- [05-Domain-Layer/03-use-cases.md](../05-Domain-Layer/03-use-cases.md) — gating tier table; RechargeUseCase gap.
- [01-keychain.md](./01-keychain.md) — Keychain stores the App Attest key identifier.
- ROADMAP P0 #4 (kill-switch/remote feature flag), #39 (Recharge/RequestMoney gates).
