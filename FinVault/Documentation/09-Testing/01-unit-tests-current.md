---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Unit Tests — Current State

> **TL;DR** — FinVault has ~20 meaningful unit tests across 5 Swift Testing suites covering the Keychain service, CryptoKit layer, certificate pinning, and the `Money` value type. All use Apple's **Swift Testing** framework (`@Suite`, `@Test`, `#expect`), not XCTest. Security-layer coverage is solid; auth, payment, transfer, networking, UI, and snapshot coverage is zero.

## Test target structure

```
FinVaultTests/
├── FinVaultTests.swift          — suite root (1 placeholder @Test)
├── Security/
│   ├── KeychainServiceTests.swift
│   ├── CryptoServiceTests.swift
│   ├── CertificatePinningValidatorTests.swift
│   └── StubKeychain.swift       — test helper, not a suite
└── Domain/
    └── MoneyTests.swift
```

## Suites

### `FinVaultTests` — `FinVaultTests.swift`

One auto-generated placeholder `@Test func example()`. No assertions. Exists as a compile check only.

---

### `KeychainServiceTests` — 5 tests, `.serialized`

Hits the **real iOS Keychain** (no stub). Must run on a physical device or Simulator with a configured passcode; tests that set `.whenPasscodeSetThisDeviceOnly` will fail on a bare Simulator.

| Test | What it verifies |
|---|---|
| `set_then_get_roundTrips_data` | Store and retrieve identical `Data` bytes |
| `set_overwrites_existing_value` | Second `set` replaces prior value under same key |
| `get_returns_nil_for_missing_key` | Miss returns `nil`, not a throw |
| `remove_of_missing_key_does_not_throw` | Idempotent remove |
| `set_then_remove_then_get_returns_nil` | Round-trip delete |

Each test uses `uniqueKey()` → `"test-\(UUID().uuidString)"` and cleans up via `defer { try? keychain.remove(key) }`.

---

### `CryptoServiceTests` — 5 tests

Uses `StubKeychain` (in-memory thread-safe `NSLock`-backed dictionary). Does **not** require a device passcode. All five tests exercise `CryptoService(keychain: StubKeychain())`.

| Test | What it verifies |
|---|---|
| `seal_then_open_roundTrips_plaintext` | AES-GCM seal → open round-trip |
| `open_rejects_tampered_ciphertext` | Byte flip in ciphertext → `VaultError` |
| `nonce_is_unique_across_seals_of_identical_plaintext` | Two seals of same data differ |
| `rotateKey_invalidates_previous_ciphertext` | New key → old ciphertext fails to open |
| `open_rejects_malformed_ciphertext` | 3-byte bogus data → `VaultError` |

---

### `CertificatePinningValidatorTests` — 3 tests

| Test | What it verifies |
|---|---|
| `empty_pin_set_initializes_cleanly` | `pinnedSPKIHashes` is empty after `[]` init |
| `pin_set_preserves_hashes` | Two 32-byte hashes stored and retrievable |
| `spkiSHA256_returns_nil_for_malformed_certificate` | Bogus `CFData` yields `nil` or valid 32-byte result |

Note: no test exercises the trust-evaluation path (`CertificatePinningValidator` against a live certificate chain). That requires a pre-built `SecCertificate` fixture.

---

### `MoneyTests` — 6 tests

| Test | What it verifies |
|---|---|
| `zero_has_amount_zero` | `Money.zero` → amount=0, currency="USD" |
| `addition_of_same_currency_sums_amounts` | `+` operator |
| `subtraction_of_same_currency_differences_amounts` | `-` operator |
| `isPositive_detects_positive_amount` | Positive/zero edge |
| `isNegative_detects_negative_amount` | Negative edge |
| `formatted_uses_currency_code` | `"1,234.56"` present in formatted output |

---

## `StubKeychain` helper

`final class StubKeychain: KeychainServicing, @unchecked Sendable`

- Thread-safe via `NSLock`.
- Supports `throwOnSet: VaultError?` and `throwOnGet: VaultError?` for error-injection tests.
- `reset()` clears store and error flags — useful for multi-test reuse.
- Does **not** persist across process boundaries (in-memory only).

## Coverage gaps

| Area | Gap |
|---|---|
| Biometric auth | `BiometricAuthenticator` and `UnlockUseCase` — zero tests. Requires `LAContext` injection protocol. |
| App Attest | `AppAttestService` — zero tests. Requires `DCAppAttestService` abstraction. |
| OTP use case | `OTPUseCase.issue()` / `.verify()` — zero tests. Pure logic; easily unit-testable. |
| Auth flow | All `Mock*UseCase` / `MockSignInUseCase` — zero tests. |
| Transfer | `TransferCoordinator`, `TransferFormViewModel`, `TransferOTPViewModel`, `TransferConfirmViewModel` — zero tests. |
| Payment | `PaymentViewModel`, `RazorpayManager` — zero tests. |
| Networking | `RetryPolicy`, `PinnedURLSessionDelegate` — zero tests. |
| UI / Snapshot | No snapshot tests anywhere. |
| Repository | Mock repo state mutations untested. |
| Integration | No end-to-end flow tests against mock stack. |

## TODO

- [ ] Add `OTPUseCaseTests` — pure synchronous logic, no mocking needed. Should be the next easiest win after Money tests.
- [ ] Add `LAContextProviding` protocol; inject into `BiometricAuthenticator`. Write lockout-at-3 and expiry-at-30s tests.
- [ ] Add `KeychainServiceTests` on Simulator passcode guard (skip annotation when passcode absent).
- [ ] Add `CertificatePinningValidatorTests` trust/reject path with constructed `SecCertificate` fixtures.
- [ ] Add `RetryPolicyTests` — pure Sendable struct, no networking needed.

## See also

- [02-test-strategy.md](./02-test-strategy.md) — what the full test pyramid should look like.
- [07-Security/01-keychain.md](../07-Security/01-keychain.md) — Keychain service details.
- [07-Security/04-cryptokit.md](../07-Security/04-cryptokit.md) — CryptoService details.
