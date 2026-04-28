---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Test Strategy

> **TL;DR** — FinVault targets the Swift Testing framework for all new tests. Current coverage sits at the narrow peak of the pyramid: 20 tests, security-layer + domain only. No snapshot, UI, integration, or CI tests exist. This doc maps intended strategy to current state and identifies the ordered path forward.

## Framework choice: Swift Testing

All test files use `import Testing`, `@Suite`, `@Test`, and `#expect`. XCTest is not used in the test target (the `FinVaultUITests` target is separate and thin). New tests **must** use Swift Testing.

Key Swift Testing affordances used (or recommended):

| Feature | Usage in FinVault |
|---|---|
| `@Suite(..., .serialized)` | `KeychainServiceTests` — prevents Keychain race |
| `#expect(throws:)` | `CryptoServiceTests` tamper and malformed cases |
| `defer` cleanup | Keychain tests remove test keys on exit |
| `@Test` async functions | Allowed; required for async use-case tests |

## Intended test pyramid

```
         ┌─────────────────┐
         │   UI / E2E      │  (none today)
         ├─────────────────┤
         │  Snapshot tests │  (none today)
         ├─────────────────┤
         │ Integration     │  (none today)
         ├─────────────────┤
         │   Unit tests    │  ← current coverage: ~20 tests
         └─────────────────┘
```

### Layer 1 — Unit tests (target: 200+ tests)

What qualifies:
- Pure value-type logic (Money, VaultError, validators).
- Use-case logic via injected protocol doubles.
- ViewModel state machines via injected doubles.
- Security primitives with stubbed collaborators.

Current count: ~20. Gap: ~180.

### Layer 2 — Integration tests (target: 15–20 flows)

Run against the mock stack in-process. Cover end-to-end use-case chains:

- Sign-in → session stored → OTP issued → OTP verified → unlock.
- Transfer form → OTP → confirm → receipt appended to audit log.
- Rotate key → prior ciphertext invalidated → Settings reloads.

No real network; use `AppContainer(launchArguments: ["-useMockRepos"])`.

### Layer 3 — Snapshot tests (target: 1 per screen, light + dark)

Suggested library: **swift-snapshot-testing** (Point-Free). Captures SwiftUI views as PNG or inline text.

Minimum coverage:
- `SplashView` — no state.
- `UnlockView` — biometric available / not enrolled / locked.
- `TransferFormView` — empty / filled / error states.
- `PaymentTabView` — method picker + each method's form.
- `SettingsView` — loaded state with audit rows.

### Layer 4 — UI tests (target: 5 critical flows)

`FinVaultUITests` target exists (`FinVaultUITestsLaunchTests`). Currently a launch screenshot only.

Minimum critical flows:
1. App launch → splash → biometric unlock → home tab visible.
2. Navigate to Transfer → fill form → OTP → confirm → success screen.
3. Logout → auth screen shown.
4. Settings → rotate key → success message.
5. Payment tab → select method → proceed button enabled.

## CI — none today

No `.github/workflows/` exists. Required before any external contribution or App Store submission.

Recommended matrix:

```yaml
jobs:
  test:
    runs-on: macos-15
    steps:
      - uses: actions/checkout@v4
      - name: Build + test
        run: |
          xcodebuild test \
            -scheme FinVault \
            -destination 'platform=iOS Simulator,name=iPhone 16,OS=latest' \
            -resultBundlePath TestResults
      - name: SwiftLint
        run: swiftlint lint --strict
```

## Testing patterns in FinVault

### Pattern A — protocol injection (preferred)

```swift
// Production:  container.cryptoService  (real CryptoService)
// Test:        CryptoService(keychain: StubKeychain())
```

Used in `CryptoServiceTests`. Extend to all use cases.

### Pattern B — real subsystem (integration flavour)

```swift
// KeychainServiceTests hits the real iOS Keychain.
// Mark with .disabled("No passcode") when running headless.
```

### Pattern C — mock use case in ViewModel tests

```swift
struct MockSubmitTransfer: SubmitTransferUseCasing {
    var result: TransferReceipt = .fixture
    func execute(_ r: TransferRequest) async throws -> TransferReceipt { result }
}
let vm = TransferConfirmViewModel(request: .fixture, accounts: [], submit: MockSubmitTransfer())
```

Not yet written; `TransferConfirmViewModel` tests don't exist today.

## TODO

- [ ] Add `OTPUseCaseTests` — purely synchronous; no mock needed.
- [ ] Add `TransferConfirmViewModelTests` — inject `MockSubmitTransfer`.
- [ ] Add `TransferOTPViewModelTests` — inject `MockOTPUseCase`.
- [ ] Add `UnlockViewModelTests` — inject `MockUnlockUseCase` + `MockLAContext`.
- [ ] Add `SettingsViewModelTests` — inject mock audit log + mock attest service.
- [ ] Wire `FinVaultUITests` to cover unlock + transfer happy paths.
- [ ] Add `.github/workflows/test.yml` CI matrix.
- [ ] Add swift-snapshot-testing and first snapshot for `SplashView`.
- [ ] Document Simulator passcode requirement in `CONTRIBUTING.md`.

## See also

- [01-unit-tests-current.md](./01-unit-tests-current.md) — current test inventory.
- [03-Concurrency/01-async-await.md](../03-Concurrency/01-async-await.md) — async test patterns.
- [11-Features/04-transfer-flow.md](../11-Features/04-transfer-flow.md) — full transfer ViewModel chain to test.
