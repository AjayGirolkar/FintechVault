---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# CryptoKit — Symmetric Encryption

> **TL;DR** — `CryptoService` wraps CryptoKit's `AES.GCM` behind a `CryptoServicing` protocol (`seal/open/rotateKey`). A 256-bit `SymmetricKey` is lazily created on first use and stored in Keychain under `.whenPasscodeSetThisDeviceOnly`. Sealing packs nonce + ciphertext + tag into a single `Data` blob via `sealedBox.combined`. Five tests use a `StubKeychain` (in-memory). Key gaps: the key is stored without biometric protection (`.whenPasscodeSetThisDeviceOnly` not `.biometricCurrentSet`), `rotateKey()` generates a new key but does not re-encrypt any existing data, and `SecureStoreActor.reEncryptAll()` is a no-op — so key rotation exists only as a Keychain delete + regenerate.

## Concept

AES-GCM (Galois/Counter Mode) is authenticated encryption: it produces both ciphertext (confidentiality) and an authentication tag (integrity). `AES.GCM.open` rejects ciphertext whose tag doesn't verify — tampered data throws rather than returning garbage plaintext. CryptoKit handles nonce generation internally; each `seal` call produces a fresh random nonce, so sealing identical plaintext twice yields different ciphertext.

## Why it matters

- **PAN / Aadhaar at rest.** Sensitive field values are intended to be sealed before storage, opened only on authenticated read.
- **Audit log detail fields.** `SecureStoreActor.reEncryptAll()` is meant to re-seal audit detail strings after key rotation.
- **Key rotation safety.** If a key is suspected compromised, `rotateKey()` should mint a new key and re-seal all existing ciphertext under it. Today it does the first part only.

## In FinVault

### Protocol

```swift
protocol CryptoServicing: Sendable {
    func seal(_ plaintext: Data) throws -> Data
    func open(_ combined: Data) throws -> Data
    func rotateKey() throws
}
```

(See [CryptoService.swift:4-8](../../FinVault/FinVault/Data/Security/CryptoService.swift#L4-L8).) Caller works in `Data` — encoding/decoding is the caller's responsibility.

### Key management — `loadOrCreateKey()`

```swift
private func loadOrCreateKey() throws -> SymmetricKey {
    if let data = try keychain.get("crypto.masterKey.v1", prompt: nil) {
        return SymmetricKey(data: data)
    }
    let key = SymmetricKey(size: .bits256)
    let rawData = key.withUnsafeBytes { Data($0) }
    try keychain.set(rawData, for: "crypto.masterKey.v1", protection: .whenPasscodeSetThisDeviceOnly)
    return key
}
```

(See [CryptoService.swift:54-62](../../FinVault/FinVault/Data/Security/CryptoService.swift#L54-L62).) Lazy — reads Keychain first, creates and persists only if absent. `SymmetricKey(size: .bits256)` generates a cryptographically random 256-bit key via the Secure Enclave RNG.

**Protection gap:** stored under `.whenPasscodeSetThisDeviceOnly`, not `.biometricCurrentSet`. Any process on the device that can call Keychain `get` without a biometric prompt can read the master key while the device is unlocked. A `.biometricCurrentSet` key requires Face ID / Touch ID or passcode at read time. ROADMAP P0 #42.

### `seal`

```swift
func seal(_ plaintext: Data) throws -> Data {
    let key = try loadOrCreateKey()
    let sealedBox = try AES.GCM.seal(plaintext, using: key)   // nonce auto-generated
    guard let combined = sealedBox.combined else {
        throw VaultError.crypto(.invalidCiphertext)
    }
    return combined
}
```

(See [CryptoService.swift:18-30](../../FinVault/FinVault/Data/Security/CryptoService.swift#L18-L30).) `sealedBox.combined` is `nonce (12 bytes) + ciphertext + tag (16 bytes)` concatenated. This is the standard CryptoKit "combined" representation — self-contained and round-trippable without separate nonce storage.

### `open`

```swift
func open(_ combined: Data) throws -> Data {
    let key = try loadOrCreateKey()
    let sealedBox = try AES.GCM.SealedBox(combined: combined)
    return try AES.GCM.open(sealedBox, using: key)
}
```

(See [CryptoService.swift:32-47](../../FinVault/FinVault/Data/Security/CryptoService.swift#L32-L47).) `SealedBox(combined:)` parses the nonce + ciphertext + tag layout. `AES.GCM.open` verifies the tag before decrypting — throws `CryptoKitError.authenticationFailure` on tamper. Both CryptoKit errors are mapped to `VaultError.crypto(.authenticationFailed)`.

### `rotateKey()`

```swift
func rotateKey() throws {
    try keychain.remove("crypto.masterKey.v1")
    _ = try loadOrCreateKey()    // creates and stores a new key
}
```

(See [CryptoService.swift:49-52](../../FinVault/FinVault/Data/Security/CryptoService.swift#L49-L52).) Two-step: delete old key, create new key. Any ciphertext sealed under the old key is now **permanently unreadable** — `open` will fail with authentication failure. There is no re-encryption step because `SecureStoreActor` holds no persisted ciphertext (P0 #41, #42). Once real persistence lands, `rotateKey()` must be preceded by a read-and-re-seal pass over all stored records.

### Tests (`CryptoServiceTests`)

All five tests inject `StubKeychain` (in-memory dictionary, no real Keychain):

| Test | What it proves |
|---|---|
| `seal_then_open_roundTrips_plaintext` | Basic encrypt/decrypt correctness |
| `open_rejects_tampered_ciphertext` | Last byte XOR'd → `VaultError` thrown |
| `nonce_is_unique_across_seals_of_identical_plaintext` | Two seals of same plaintext differ |
| `rotateKey_invalidates_previous_ciphertext` | Old ciphertext unreadable after rotation |
| `open_rejects_malformed_ciphertext` | 3-byte blob → `VaultError` thrown |

(See [CryptoServiceTests.swift](../../FinVault/FinVaultTests/Security/CryptoServiceTests.swift).) Good coverage for the crypto layer. Gap: no test for concurrent `seal` calls (race on `loadOrCreateKey` if called without actor isolation).

### `StubKeychain` (used in tests)

In-memory dictionary behind `KeychainServicing`. Lives in `FinVaultTests/Security/`. Enables tests to run without Simulator keychain entitlements.

## Best practices observed

- **AES-GCM** — authenticated encryption; tamper detection built in.
- **256-bit key** — current recommendation; future-proof vs AES-128.
- **CryptoKit nonce management** — not rolled manually; each seal is fresh-nonce.
- **`combined` representation** — nonce bundled with ciphertext; no separate nonce tracking needed.
- **`StubKeychain` for tests** — no Simulator keychain entitlement needed; tests run in CI.

## Pitfalls

- **Key stored without biometric gate.** `.whenPasscodeSetThisDeviceOnly` permits read without user gesture. Should be `.biometricCurrentSet` for a production encryption key.
- **`rotateKey()` destroys old ciphertext.** Any sealed data becomes inaccessible. Must re-encrypt before removing old key.
- **`SecureStoreActor.reEncryptAll()` is a no-op** — opens + seals + discards result. See [06-Data-Layer/02-secure-store-actor.md](../06-Data-Layer/02-secure-store-actor.md). Real re-encryption requires persisted ciphertext.
- **`loadOrCreateKey()` called on every `seal/open`.** Two Keychain reads per round-trip. Fine for low-frequency operations; a real impl should cache the in-memory key for the session lifetime.
- **`CryptoService` is a struct**, but `loadOrCreateKey()` has a write side-effect (stores key on first call). Not thread-safe without an enclosing actor or lock. Currently safe because calls go through `SecureStoreActor`, but direct use from concurrent code would race.

## TODO

- ROADMAP P0 #42 — change key protection to `.biometricCurrentSet` once real persistence lands.
- ROADMAP P0 #41 — implement `SecureStoreActor.reEncryptAll()`: iterate stored ciphertext, open with old key, seal with new key, write back.
- P1 — Cache `SymmetricKey` in memory for session lifetime; evict on lock/background.
- P1 — Add concurrent `seal` stress test.
- P2 — Consider key versioning (`crypto.masterKey.v2`) so a future rotation can read v1 records during migration before removing the old key.

## See also

- [01-keychain.md](./01-keychain.md) — stores the symmetric key.
- [06-Data-Layer/02-secure-store-actor.md](../06-Data-Layer/02-secure-store-actor.md) — `reEncryptAll()` no-op.
- [05-Domain-Layer/03-use-cases.md](../05-Domain-Layer/03-use-cases.md) — `RotateKeyUseCase` calls `rotateKey()`.
- ROADMAP P0 #40 (RotateKeyUseCase missing biometric gate), #41 (reEncryptAll no-op), #42 (in-memory only).
