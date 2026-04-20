---
doc: 05-testing-strategy
status: draft
owner: engineering
last-updated: 2026-04-20
---

# 05 — Testing Strategy

> Builds on the existing test conventions in [finvault-conventions](../.claude/skills/finvault-conventions/SKILL.md). Every new tab inherits the same rules.

## Coverage targets

| Layer | Target | Rationale |
|---|---|---|
| Security (`Data/Security/`, `Data/Networking/`) | **≥ 70%** (unchanged) | Original S4 criterion — must not regress |
| Domain (`Domain/UseCases/`, `Domain/Entities/`) | **≥ 60%** | New floor; use cases are the business logic |
| Data repositories (`Data/Repositories/Mock*`) | **≥ 40%** | Shapes are trivial; test the non-trivial bits (filters, seeding) |
| Presentation (`Presentation/*/ViewModel`) | **State transitions ≥ 50%** | Every `State` enum case should be exercised |
| UI (XCUITest) | One smoke test per tab + flagship transfer preserved | Integration proof |

Measured via Xcode's built-in coverage on the `FinVault` test target.

## Test pyramid

```
            /\
           /  \     ← XCUITest (few, slow, end-to-end)
          /----\
         /      \   ← ViewModel tests (medium, fast-ish, state transitions)
        /--------\
       /          \ ← Use case tests (many, fast, pure logic)
      /            \
     /--------------\← Repository / Entity tests (many, fastest, pure data)
```

Prioritise use cases and ViewModels; keep XCUITest lean (each one costs ~30s+ in CI).

## Test file layout (matches source layout)

```
FinVault/FinVaultTests/
├── Domain/
│   ├── Entities/
│   │   ├── MoneyTests.swift                   (existing)
│   │   ├── AuditEventKindTests.swift          (new — additive enum cases encode/decode)
│   │   └── ...
│   └── UseCases/
│       ├── LoadDashboardUseCaseTests.swift    (existing if present)
│       ├── LoadHomeSnapshotUseCaseTests.swift (new)
│       ├── LoadPortfolioUseCaseTests.swift    (new)
│       ├── ScanQRUseCaseTests.swift           (new)
│       ├── PayViaUPIUseCaseTests.swift        (new)
│       ├── PayBillUseCaseTests.swift          (new)
│       ├── RechargeUseCaseTests.swift         (new)
│       ├── SearchTrainsUseCaseTests.swift     (new)
│       ├── SearchFlightsUseCaseTests.swift    (new)
│       ├── LoadAccountsOverviewUseCaseTests.swift (new)
│       ├── RevealCardPANUseCaseTests.swift    (new)
│       ├── UpdateProfileUseCaseTests.swift    (new)
│       └── ...
├── Data/
│   ├── Repositories/
│   │   ├── MockBillersRepositoryTests.swift   (new — filter by category, search)
│   │   ├── MockOperatorsRepositoryTests.swift (new — operator detection logic)
│   │   ├── MockPortfolioRepositoryTests.swift (new — sum logic across classes)
│   │   └── ...
│   └── Persistence/
│       └── SecureStoreActorTests.swift        (new — seed + seal/open round-trip per namespace)
├── Security/
│   ├── KeychainServiceTests.swift             (existing — unchanged)
│   ├── CryptoServiceTests.swift               (existing — unchanged)
│   ├── CertificatePinningValidatorTests.swift (existing — unchanged)
│   ├── BiometricReauthMatrixTests.swift       (new — asserts each flow calls biometric)
│   └── StubKeychain.swift                     (existing)
├── Presentation/
│   ├── HomeTabViewModelTests.swift            (new)
│   ├── WealthTabViewModelTests.swift          (new)
│   ├── TransactionsTabViewModelTests.swift    (new)
│   ├── AccountsTabViewModelTests.swift        (new)
│   ├── ProfileTabViewModelTests.swift         (new)
│   ├── QRScannerViewModelTests.swift          (new)
│   └── ...
└── TestSupport/
    ├── Fixtures.swift                         (new — shared test fixtures, non-bundled)
    ├── StubBiometricAuthenticator.swift       (existing — moved or reused)
    ├── StubAppAttestService.swift             (existing — reused)
    ├── StubRepositories.swift                 (new — simple in-memory stubs per repo protocol)
    └── ClockSupport.swift                     (new — controllable Date for OTP/TTL tests)
```

## Test-double strategy (per protocol)

For every new repository protocol, **two concrete implementations** exist:

1. **`Mock<Name>Repository`** — lives in `Data/Repositories/`, ships with the app, reads bundled JSON. Used in production build and in tests that exercise realistic data.
2. **`Stub<Name>Repository`** — lives in `FinVaultTests/TestSupport/`, simple in-memory, deterministic, controllable. Used for unit tests that want to isolate a use case or ViewModel.

Both implement the same `<Name>Repositorying` protocol. The use case or ViewModel under test depends on the protocol, not the concrete type.

## Use case test template

```swift
final class <Name>UseCaseTests: XCTestCase {
    private var sut: <Name>UseCase!
    private var stubRepo: Stub<X>Repository!
    private var stubBiometric: StubBiometricAuthenticator!

    override func setUp() {
        stubRepo = Stub<X>Repository(seed: .happyPath)
        stubBiometric = StubBiometricAuthenticator(mode: .alwaysSucceed)
        sut = <Name>UseCase(repo: stubRepo, biometric: stubBiometric, audit: StubAuditLogRepo())
    }

    func test_execute_happyPath_returnsReceipt() async throws {
        let result = try await sut.execute(...)
        XCTAssertEqual(result.status, .succeeded)
    }

    func test_execute_biometricCancelled_throwsBiometricFailure() async {
        stubBiometric.mode = .alwaysFail(.userCancel)
        do { _ = try await sut.execute(...); XCTFail("expected throw") }
        catch let VaultError.biometric(.userCancel) { /* ok */ }
        catch { XCTFail("wrong error: \(error)") }
    }

    func test_execute_failure_emitsFailedAuditEvent() async { ... }
}
```

## Per-tab test matrix

Each tab's doc lists its own MVP acceptance criteria. The entries below are the **engineering** test minimums (unit + UI) that every tab must satisfy before it is considered complete.

### Home tab
- **Unit**: `LoadHomeSnapshotUseCaseTests` covers happy / empty / error.
- **VM**: `HomeTabViewModelTests` covers `.loading → .loaded → .error → .loading (on retry)`.
- **UI**: `HomeSmokeUITest` — app unlocks, Home renders, tap a quick-action tile, verify Transactions tab opens with correct deep-link route.

### Wealth tab
- **Unit**: `LoadPortfolioUseCaseTests`, `LoadHoldingsForClassUseCaseTests`, `LoadHoldingDetailUseCaseTests`.
- **VM**: `WealthTabViewModelTests` covers net-worth hero + per-asset-class sections + empty state (no holdings).
- **UI**: `WealthSmokeUITest` — tab open, scroll, tap an asset class, holdings list appears, tap a holding, detail + chart appears.

### Transactions tab
- **Unit**: `ScanQRUseCaseTests` (valid / invalid / expired / tampered payload), `PayViaUPIUseCaseTests`, `PayBillUseCaseTests`, `RechargeUseCaseTests`, `SearchTrainsUseCaseTests`, `SearchFlightsUseCaseTests`.
- **VM**: each sub-flow has its own VM tests.
- **UI**: **Flagship transfer test** (existing — must stay green). Plus: `QRPermissionDeniedUITest`, `BillPaymentHappyPathUITest`, `RechargeHappyPathUITest`.

### Accounts tab
- **Unit**: `LoadAccountsOverviewUseCaseTests`, `RevealCardPANUseCaseTests` (biometric gated), `CreateAutopayMandateUseCaseTests`.
- **VM**: `AccountsTabViewModelTests`, `CardDetailViewModelTests`.
- **UI**: `AccountsSmokeUITest` — tab open, see cards + accounts, tap a card, attempt reveal PAN (biometric stub succeeds), PAN visible briefly.

### Profile tab
- **Unit**: `UpdateProfileUseCaseTests`, `UpsertAddressUseCaseTests`, `ManageBeneficiariesUseCaseTests`, `UpdatePreferencesUseCaseTests`.
- **VM**: state transitions when toggling hide-amounts, changing lock timer.
- **UI**: `ProfileSmokeUITest` — tab open, scroll, toggle hide-amounts, verify amounts masked on Home.

## Security-specific tests (new or extended)

### `BiometricReauthMatrixTests.swift` (new)
Parameterised test that asserts, for each flow in the matrix of [03-security-and-compliance.md](03-security-and-compliance.md), the relevant use case calls `BiometricAuthenticator.authenticate(reason:)` at least once with a non-empty reason string. Uses a spy implementation of `BiometricAuthenticating`.

### QR payload validation tests (`ScanQRUseCaseTests.swift`)
- Valid UPI intent URL → resolves to `PaymentIntent` with correct amount + VPA.
- Malformed URL → `VaultError.upi(.qrPayloadInvalid)`.
- Non-UPI URL (http://evil.example) → rejected.
- Amount mismatch (embedded amount vs user override) → returned to user for confirmation.
- Expired QR (if payload has `tr` field older than 5 minutes — per stretch) → `.qrPayloadExpired`.

### Sensitive-field masking tests
- `Money.formatted(style: .masked)` returns `₹••••••`.
- `AmountLabel` with `hideAmounts = true` renders masked form.
- `MaskedIdentifier` never surfaces full value through its public API.

## Launch argument fakes (extends existing set)

The `AppContainer` already honours `-uiTest`, `-fakeBiometricSuccess`, `-fakeBiometricFail`, `-useRemoteRepo`. Extend with:

| Launch arg | Effect |
|---|---|
| `-fakeQRScan=<payload>` | Injects a payload into the QR scanner VM without requiring camera |
| `-seedWealthFixture=<name>` | Selects alt wealth fixture: `growth` (all green), `flat`, `loss`, `empty` |
| `-seedBillsFixture=<name>` | `withDue`, `allPaid`, `empty` |
| `-mockBillerResponse=<outcome>` | `success`, `fail`, `timeout` — forces next bill payment outcome |
| `-mockTravelResponse=<outcome>` | Same for travel bookings |
| `-fakeNotifications=<count>` | Seeds N unread notifications |
| `-disableAnimations` | Kills animations for deterministic XCUITest |
| `-forceHideAmounts` | Starts app with hide-amounts ON |

All read once in `AppContainer` init; never polled.

## XCUITest baselines

### Preserved: flagship transfer test
The existing [FinVaultUITests.swift](../FinVault/FinVaultUITests/FinVaultUITests.swift) flow (unlock → transfer → success) must pass unmodified after the tab migration. Only launch args change: adds `-seedDefaultTab=transactions` so the test lands on the Transactions tab by default.

### New smoke tests (one per tab)
Each ~15–20s, covers: launch → unlock → switch to target tab → render happy path → tap one primary CTA → verify navigation or state change → return.

### New edge-case tests
- QR permission denied → "Open Settings" appears.
- Biometric lockout → countdown visible, retry disabled.
- Degraded attestation banner visible on simulator.
- Hide-amounts toggle masks home hero.

### Not in MVP UI tests
- Full bill payment end-to-end (many screens; covered by VM tests + one smoke tap)
- Full portfolio linking flow (covered by VM tests)
- Full travel booking flow (covered by VM tests)

## Snapshot / preview testing (stretch)

Not adopted in MVP (adds dependencies). SwiftUI `#Preview` canvases used instead for visual verification during development — each View must ship at least one preview covering its happy path and one preview covering its primary error/empty state (matches current convention).

## Testing the existing system (regression matrix)

Before the first tab PR merges, verify:

- [ ] All existing unit tests pass
- [ ] Flagship transfer XCUITest passes on iOS 17 simulator
- [ ] Coverage report shows security layer ≥ 70%
- [ ] No `print` / `NSLog` introduced (SwiftLint)
- [ ] No force-unwrap introduced (SwiftLint)

## CI note

Original REQUIREMENTS.md lists CI as out of scope. Not changing that. Developers run `xcodebuild test -scheme FinVault -destination 'platform=iOS Simulator,name=iPhone 15,OS=17.5'` locally.

## Open questions

1. Introduce `swift-snapshot-testing` for per-tab layout locks? (Default: no — conflicts with "Apple frameworks only" rule; defer.)
2. Add a performance XCTest for tab-switch latency? (Default: no — SwiftUI tab switches are trivial; skip unless regressions appear.)
3. Should the existing `FinVaultUITestsLaunchTests.swift` launch performance test be expanded to measure post-unlock-to-tab-render time? (Default: yes — minimal cost, meaningful signal.)
