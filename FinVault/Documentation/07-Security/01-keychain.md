---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Keychain

> **TL;DR** — `KeychainService` wraps Apple's Security framework behind a 3-method `KeychainServicing` protocol (`set/get/remove`). Two protection tiers are defined: `whenPasscodeSetThisDeviceOnly` (no biometric prompt on read) and `biometricCurrentSet` (requires Face ID/Touch ID or device passcode, via `SecAccessControl`). Only `kSecClassGenericPassword` items are used. Five unit tests hit the real Keychain. Key gaps: `kSecUseOperationPrompt` is deprecated, and `biometricCurrentSet` is not yet consumed by any Keychain write in production paths.

## Concept

iOS Keychain is a hardware-backed encrypted storage area managed by the OS. Items survive app reinstalls (unless explicitly constrained). Access is governed by:

- **Accessibility** — when iOS permits the raw read (device locked, unlocked, after first unlock, etc.).
- **Access control** — whether a biometric or passcode challenge is required *at read time*.

These two axes are orthogonal: an item can be accessible-when-unlocked but still require Face ID to hand the bytes to you.

## Why it matters

- **Encryption keys never in memory at rest.** A `CryptoServicing` key written to Keychain under `.biometricCurrentSet` can only be read with a biometric gesture. If the device is stolen locked, the key is unreachable.
- **Lockout counters survive restarts.** `BiometricAuthenticator`'s attempt counter and lockout-until timestamp are stored in Keychain so killing the app does not reset them.
- **App Attest key ID is durable.** `AppAttestService` stores the key identifier string in Keychain so it survives across launches without re-generating.

## In FinVault

### Protocol surface

```swift
protocol KeychainServicing: Sendable {
    func set(_ data: Data, for key: String, protection: KeychainProtection) throws
    func get(_ key: String, prompt: String?) throws -> Data?
    func remove(_ key: String) throws
}
```

(See [KeychainService.swift:4-8](../../FinVault/FinVault/Data/Security/KeychainService.swift#L4-L8).) Three operations, no update — the impl deletes then adds on every `set`. Storing `Data` only; callers own encoding/decoding.

### Protection tiers

```swift
enum KeychainProtection: Sendable {
    case whenPasscodeSetThisDeviceOnly   // no biometric prompt; item tied to device passcode existing
    case biometricCurrentSet             // biometric or device-passcode required at read time
}
```

(See [KeychainService.swift:10-37](../../FinVault/FinVault/Data/Security/KeychainService.swift#L10-L37).)

| Case | `kSecAttrAccessible` | `SecAccessControl` flags |
|---|---|---|
| `.whenPasscodeSetThisDeviceOnly` | `kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly` | none |
| `.biometricCurrentSet` | `kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly` | `.biometryCurrentSet + .or + .devicePasscode` |

Both cases use the same `accessibility` constant — items exist only as long as the device has a passcode set, and are scoped to this device (never migrate to a new device via iCloud Keychain backup). The `.biometricCurrentSet` case additionally invalidates the item if the enrolled biometric set changes (new fingerprint enrolled, Face ID re-enrolled).

### Item class and service identifier

```swift
kSecClass as String: kSecClassGenericPassword,
kSecAttrService as String: "com.ajaygirolkar.fintechvault.keychain",
kSecAttrAccount as String: key
```

(See [KeychainService.swift:49-52](../../FinVault/FinVault/Data/Security/KeychainService.swift#L49-L52).) Only `kSecClassGenericPassword` is used — no certificates, asymmetric keys, or internet passwords. Every item is namespaced by the service constant so items from other apps or test runs do not collide.

### Delete-before-add pattern

```swift
SecItemDelete(attributes as CFDictionary)
let status = SecItemAdd(attributes as CFDictionary, nil)
```

(See [KeychainService.swift:65-66](../../FinVault/FinVault/Data/Security/KeychainService.swift#L65-L66).) No `SecItemUpdate` call. Simpler at the cost of a potential race window between delete and add — acceptable since the actor or protocol callers serialize access.

### Error mapping

| OSStatus | `VaultError` |
|---|---|
| `errSecItemNotFound` | `.keychain(.itemNotFound)` |
| `errSecDuplicateItem` | `.keychain(.duplicate)` |
| `errSecAuthFailed` | `.keychain(.authFailed)` |
| `errSecInteractionNotAllowed` | `.keychain(.interactionNotAllowed)` |
| other | `.keychain(.unhandled(status:))` |

(See [KeychainService.swift:107-116](../../FinVault/FinVault/Data/Security/KeychainService.swift#L107-L116).) `.interactionNotAllowed` surfaces when the app tries to read a biometric-protected item from a background extension or while device is locked — callers can catch this and surface a re-auth prompt.

### Optional access group

`init(accessGroup: String? = nil)` — wires `kSecAttrAccessGroup` when set. Not used by any current call site (AppContainer passes no group). Required if a WidgetKit extension or app extension needs to share Keychain items.

### `@unchecked Sendable`

`KeychainService` is a struct with no mutable stored properties, so it is structurally `Sendable`. The `@unchecked` marker exists because `SecAccessControl` (a Core Foundation type) is not automatically `Sendable` — it is created inside the method and not stored, so this is safe.

### Tests

Five tests in [KeychainServiceTests.swift](../../FinVault/FinVaultTests/Security/KeychainServiceTests.swift) hit the **real Keychain** (no mock). Suite is `.serialized` — concurrent Keychain access from tests is serialized by the test runner. Coverage:

- Round-trip `set → get`
- Overwrite (`set → set → get` returns second)
- Missing key returns `nil`
- Remove of missing key does not throw
- `set → remove → get` returns `nil`

`biometricCurrentSet` protection is not unit tested (requires device with enrolled biometric; cannot run in CI Simulator).

### Current consumers

| Item | Key | Protection |
|---|---|---|
| Biometric attempt counter | `"biometric.attemptCount"` | `.whenPasscodeSetThisDeviceOnly` |
| Biometric lockout timestamp | `"biometric.lockoutUntil"` | `.whenPasscodeSetThisDeviceOnly` |
| App Attest key identifier | `"attest.keyId.v1"` | `.whenPasscodeSetThisDeviceOnly` |
| Encryption key (intended) | TBD | `.biometricCurrentSet` (not yet wired) |

`biometricCurrentSet` is defined but no production write path uses it today — `CryptoService` does not yet persist its key to Keychain. ROADMAP P0 #42.

## Best practices observed

- **Two-tier protection** — design is correct; the enum covers the two most common real-world cases.
- **`kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly`** — strongest accessibility constant. Items wiped if passcode removed; never migrated off-device.
- **`.biometryCurrentSet + .or + .devicePasscode`** — biometric-or-passcode access control. User can fall back to passcode if Face ID fails.
- **Real Keychain in tests** — tests validate actual OS behaviour, not mocked behaviour.

## Pitfalls

- **`kSecUseOperationPrompt` is deprecated** (iOS 9 era). The `prompt:` parameter on `get` is passed as this key. Correct approach is to attach an `LAContext` with a pre-evaluated policy via `kSecUseAuthenticationContext`. Impact: on newer iOS the prompt string may be ignored silently. ROADMAP P1.
- **`biometricCurrentSet` unused in production paths.** The encryption key (`CryptoService`) is in-memory only (P0 #42). Until `CryptoService` persists its key to Keychain with `.biometricCurrentSet`, the protection tier has no real effect.
- **No item expiry.** Items persist until explicit `remove`. A rotated-away key's old Keychain entry is never cleaned up in `RotateKeyUseCase` today.
- **No migration versioning.** If the protection tier or service string changes, existing items become unreachable (not deleted, just orphaned). No migration strategy exists.
- **Access group not wired.** Any future extension (Widget, Share, Notification Content) that needs Keychain sharing will need the group added retroactively.

## TODO

- ROADMAP P1 — replace `kSecUseOperationPrompt` with `LAContext` + `kSecUseAuthenticationContext` pattern.
- ROADMAP P0 #42 — wire `CryptoService` key to Keychain under `.biometricCurrentSet` so encryption key survives launches with biometric protection.
- Add `.biometricCurrentSet` integration test (device-only, tagged `@available(iOS 16, *)` or behind a CI skip flag).
- Design item versioning and orphan-cleanup strategy for key rotation.

## See also

- [02-biometrics.md](./02-biometrics.md) — biometric lockout stored in Keychain.
- [03-app-attest.md](./03-app-attest.md) — App Attest key ID stored in Keychain.
- [04-cryptokit.md](./04-cryptokit.md) — encryption key intended Keychain home.
- ROADMAP P0 #40, #42 — `RotateKeyUseCase` + `SecureStoreActor` persistence.
