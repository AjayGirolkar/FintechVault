---
status: living
last-updated: 2026-05-01
covers: 90c68dc
---

# Production Roadmap

> Updated end of Session 7 (Live API slice). 81 items.

Single source of truth for production gaps. Every per-doc `## TODO` bullet is mirrored here. When an item is resolved, strike it through and add the resolving commit SHA in parentheses.

Legend:
- **P0** — must-fix before any real-money traffic.
- **P1** — should-have before public beta.
- **P2** — nice-to-have / strategic.

Sources column points to the doc that surfaced the gap.

---

## P0 — Must fix before production

| # | Item | Source |
|---|---|---|
| 1 | Finish the live-repository migration behind the now-implemented `-liveAPI` / `FINVAULT_USE_LIVE_API=1` switch. 15 `Live*Repository` impls now exist, but `auditLog`, `payments`, `operators`, `trains`, `flights`, and `bookings` remain mock-only, so "live mode" still mixes real and fake data. | [01-Architecture/01-clean-architecture](./01-Architecture/01-clean-architecture.md), [00-Overview/01-project-overview](./00-Overview/01-project-overview.md), [06-Data-Layer/04-live-repositories.md](./06-Data-Layer/04-live-repositories.md) |
| 2 | `CertificatePinningValidator` initialised with **empty SPKI hash list** in `AppContainer:31`. Pin real backend leaf+intermediate. | [00-Overview/01-project-overview](./00-Overview/01-project-overview.md), `Requirement/03-security-and-compliance.md` |
| 3 | No crash reporter wired (MetricKit / Sentry / Firebase Crashlytics). Verify and add one. | TBD Session 5/6 |
| 4 | No remote feature-flag / kill-switch system. Required to disable a flow without app update. | TBD Session 5/6 |
| 5 | Razorpay test keys handling — verify Secrets.*.xcconfig flow doesn't leak (gitignored per commit `848a2ce`, but verify build pipeline). | TBD Session 6 (Features/Payment) |
| 6 | Domain `Money` uses `precondition` for mixed-currency add/subtract — would crash in production. Convert to throwing arithmetic backed by a typed `MoneyArithmetic` error, surface in UI. | [02-Swift-Language/01-swift-essentials](./02-Swift-Language/01-swift-essentials.md), [02-Swift-Language/02-error-handling](./02-Swift-Language/02-error-handling.md) |
| 39 | `RechargeUseCase` and `RequestMoneyUseCase` move money but skip App Attest assertion. Match `PayViaUPIUseCase` / `PayBillUseCase` template. | [05-Domain-Layer/03-use-cases](./05-Domain-Layer/03-use-cases.md) |
| 40 | `RotateKeyUseCase` rotates encryption keys with no biometric re-auth gate. Add `biometricAuthenticator.authenticate(reason:)` before `cryptoService.rotateKey()`. | [05-Domain-Layer/03-use-cases](./05-Domain-Layer/03-use-cases.md) |
| 41 | `SecureStoreActor.reEncryptAll()` is a no-op (seals + opens + discards, no persisted ciphertext touched). Either implement real key rotation over actual ciphertext records or remove the method until persistence lands. | [06-Data-Layer/02-secure-store-actor](./06-Data-Layer/02-secure-store-actor.md) |
| 42 | `SecureStoreActor` is in-memory only — no SwiftData/Core Data backing, no Keychain-held key, no across-launch durability. Required before any real-money or audit-retention scenario. | [06-Data-Layer/02-secure-store-actor](./06-Data-Layer/02-secure-store-actor.md) |

## P1 — Should have before public beta

| # | Item | Source |
|---|---|---|
| 7 | Modularize into SPM packages (`FinVaultDomain`, `FinVaultDesignSystem`, `FinVaultSecurity`, `FinVaultNetworking`). | [00-Overview/02-folder-structure](./00-Overview/02-folder-structure.md), [01-Architecture/01-clean-architecture](./01-Architecture/01-clean-architecture.md) |
| 8 | Add SwiftLint custom rule (or use SPM module boundary) so `import` of `Data/*` from `Features/*` is a build error. | [01-Architecture/01-clean-architecture](./01-Architecture/01-clean-architecture.md) |
| 9 | Snapshot tests for SwiftUI views — none present today. | TBD Session 6 |
| 10 | UI test coverage thin — only `FinVaultUITests.swift` and `FinVaultUITestsLaunchTests.swift`. Cover at minimum: unlock, transfer happy path, logout. | TBD Session 6 |
| 11 | CI workflow (`.github/workflows/`) — none. Add `xcodebuild test` matrix + SwiftLint. | TBD Session 6 |
| 12 | Accessibility audit — only one `accessibilityIdentifier` on `RootTabView`; need a strategy and per-screen identifiers. | [01-Architecture/04-navigation](./01-Architecture/04-navigation.md) |
| 13 | Instruments performance baselines — no documented numbers. | TBD Session 6 |
| 14 | Localization infrastructure — no `Localizable.strings`. Strings hardcoded throughout `RootTabView`, etc. | [00-Overview/02-folder-structure](./00-Overview/02-folder-structure.md) |
| 15 | Dark-mode QA pass with `FinColors`. | [04-SwiftUI/04-design-system](./04-SwiftUI/04-design-system.md) |
| 16 | Universal-link / deep-link router on `RootTabCoordinator`. `finvault://` scheme spec'd in `Requirement/01-architecture-delta.md` but not implemented. | [01-Architecture/02-mvvm-coordinator](./01-Architecture/02-mvvm-coordinator.md), [01-Architecture/04-navigation](./01-Architecture/04-navigation.md) |
| 17 | `Resources/` is sparse — no asset variants for accessibility text sizes. | [00-Overview/02-folder-structure](./00-Overview/02-folder-structure.md) |
| 18 | Audit AuthViewModelFactory + Mock auth services for production wiring (currently mock-only despite real Firebase/Google integration in views). | [00-Overview/01-project-overview](./00-Overview/01-project-overview.md) |
| 43 | Mock repos use three isolation patterns inconsistently: struct delegating to shared `SecureStoreActor` (preferred), pure `actor`, and `final class` with un-isolated mutable state. The `final class` impls (`MockUserProfileRepository`, `MockBeneficiariesRepository`, `MockMandatesRepository`, `MockSIPsRepository`, `MockGoalsRepository`, `MockAddressesRepository`, `MockBookingsRepository`) are not Swift-6 strict-concurrency `Sendable`-correct. Migrate to Pattern A. | [06-Data-Layer/01-mock-repositories](./06-Data-Layer/01-mock-repositories.md) |
| 44 | Repository protocols lack pagination/cursor patterns. `TransactionsRepositorying`, `PaymentsRepositorying.history` need `(page: [...], cursor: String?)` shape before any production-scale dataset. Adding later is a breaking change. | [05-Domain-Layer/02-repository-protocols](./05-Domain-Layer/02-repository-protocols.md) |

## P2 — Nice to have / strategic

| # | Item | Source |
|---|---|---|
| 19 | Server-driven UI scaffold (per topic 16 from screenshot). | TBD future |
| 20 | On-device CoreML for fraud-signal scoring on transfers (per topic 20 — AI integration). | TBD future |
| 21 | Widget extension (HomeAccount balance widget). | TBD future |
| 22 | App Intents / Siri shortcuts (e.g. "Pay rent" intent). | TBD future |
| 23 | watchOS companion (balance + last 5 txns; reuses `Domain/`). | TBD future |
| 24 | `BGTaskScheduler` background sync of statements + audit log upload. | TBD future |
| 25 | Persist `selectedTab` across launches (or remember last tab post-unlock) — open question in `Requirement/01-architecture-delta.md`. | [01-Architecture/02-mvvm-coordinator](./01-Architecture/02-mvvm-coordinator.md) |
| 26 | `SceneStorage` for `path` persistence across cold launches. | [01-Architecture/04-navigation](./01-Architecture/04-navigation.md) |
| 27 | Decide whether re-auth resets per-tab paths (currently no). | [01-Architecture/04-navigation](./01-Architecture/04-navigation.md) |
| 28 | Scoped `SessionContainer` separate from `AppContainer` so logout discards secure store + repo caches atomically. | [01-Architecture/03-dependency-injection](./01-Architecture/03-dependency-injection.md) |
| 29 | `LoadDashboardUseCase` fetches `accountsRepository.fetchAccounts()` then `netWorthHistory(days:)` sequentially. Convert to `async let` fan-out. (Note: `LoadHomeSnapshotUseCase` already uses `async let` correctly — earlier draft of this entry was misattributed.) | [03-Concurrency/01-async-await](./03-Concurrency/01-async-await.md), [05-Domain-Layer/03-use-cases](./05-Domain-Layer/03-use-cases.md) |
| 30 | Multi-stage use cases (`SubmitTransferUseCase`, `LoadHomeSnapshotUseCase`, `LoadDashboardUseCase`) lack `Task.checkCancellation()` between phases — synchronous mocks ignore outer cancellation. | [03-Concurrency/03-task-cancellation](./03-Concurrency/03-task-cancellation.md) |
| 31 | `VaultError` `userMessage` strings are hard-coded English. Pipe through `String(localized:)` keyed off case names. | [02-Swift-Language/02-error-handling](./02-Swift-Language/02-error-handling.md) |
| 32 | `FinColors.success` / `.warning` / `.danger` all alias `Color.primary` — placeholder, no semantic discrimination. Pick distinct hues with WCAG-AA contrast in light + dark. | [04-SwiftUI/04-design-system](./04-SwiftUI/04-design-system.md) |
| 33 | `FinTypography` uses fixed `size:` literals — does not honor Dynamic Type. Convert to SwiftUI text-style API or text-size honoring modifiers. | [04-SwiftUI/04-design-system](./04-SwiftUI/04-design-system.md) |
| 34 | Add `FinRadius` and `FinElevation` token enums; replace literal corner radii (14, 18) and inline shadow values across `FinComponents` and feature views. | [04-SwiftUI/04-design-system](./04-SwiftUI/04-design-system.md) |
| 35 | `Features/Payment/PAYMENT_README.md` mentions `ObservableObject` / `@Published` while actual code uses `@Observable`. Doc drift. | [04-SwiftUI/01-observable-pattern](./04-SwiftUI/01-observable-pattern.md) |

## P2 additions

| # | Item | Source |
|---|---|---|
| 36 | Round-trip test that asserts every `VaultError` case has non-empty `userMessage` and `technicalReason`. Catches future leaf additions that forget either. | [02-Swift-Language/02-error-handling](./02-Swift-Language/02-error-handling.md) |
| 37 | Stress test firing N concurrent `SecureStoreActor.applyTransfer` calls; assert stable account total. Validates actor-isolation guarantees. | [03-Concurrency/02-mainactor-actors](./03-Concurrency/02-mainactor-actors.md) |
| 38 | Snapshot test that mutates `coordinator.path` to a multi-route deep-link and asserts the rendered hierarchy. | [04-SwiftUI/02-navigation-stack](./04-SwiftUI/02-navigation-stack.md) |
| 45 | `MaskedIdentifier` holds `plaintext` next to `masked`, so any `UserProfile` carries cleartext PAN/Aadhaar in memory. Add a property-wrapper redaction story or restrict `plaintext` access to a dedicated audit-logged read function. | [05-Domain-Layer/01-entities](./05-Domain-Layer/01-entities.md) |
| 46 | Inline `Mock*.seed()` static methods scattered across 6+ Mocks. Centralize into per-feature `Fixtures/<Domain>Fixture.swift` files (lowest-friction) or migrate to JSON fixture files once entities gain `Codable`. | [06-Data-Layer/03-fixtures-demo-seed](./06-Data-Layer/03-fixtures-demo-seed.md) |
| 47 | `-resetSeed` UI test launch arg missing — UI tests sharing a launch see accumulated mutations from prior tests. | [06-Data-Layer/03-fixtures-demo-seed](./06-Data-Layer/03-fixtures-demo-seed.md) |
| 48 | `-mockLatency=<ms>` and `-mockRandomFailure` launch args for loading-state and error-handling QA. | [06-Data-Layer/01-mock-repositories](./06-Data-Layer/01-mock-repositories.md) |
| 49 | `SecureStoreActor.netWorthHistory()` infers home currency from `accounts.first?.balance.currencyCode`. Multi-currency portfolio would mis-aggregate. Move home currency into a `UserPreferences`/seed entity. | [06-Data-Layer/02-secure-store-actor](./06-Data-Layer/02-secure-store-actor.md) |
| 50 | `DeleteAccountUseCase.fetchBlockingDues()` returns hardcoded `["HDFC Credit card ₹12,340"]` from inside a use case (Mock concern in Domain). Move to `MockUserProfileRepository`. | [05-Domain-Layer/03-use-cases](./05-Domain-Layer/03-use-cases.md) |
| 51 | Replace pinned `"Ajay Girolkar"` profile fixture with a generic placeholder before any external demo or App Store submission. | [06-Data-Layer/03-fixtures-demo-seed](./06-Data-Layer/03-fixtures-demo-seed.md) |

---

## Resolution log

When an item is closed, append a line:

```
- [x] #2 SPKI pinning populated with real backend hashes (commit abc1234, 2026-MM-DD).
```

- [~] #3 Crash/metrics — `MetricsSubscriber` (MetricKit) added + registered in `FinVaultApp.init` (ADR-0004, 2026-06-21). **Staged:** backend ingest of `jsonRepresentation()` + dSYM upload from CI.
- [~] #4 Feature flags/kill-switch — `FeatureFlag` + `FeatureFlagProviding` + `RemoteFeatureFlagProvider` (actor, TTL, last-known-good) added (ADR-0005, 2026-06-21). **Staged:** `feature_flags` table + Edge Fn + `AppContainer` wiring + gate call sites.
- [x] #11 CI — `.github/workflows/ci.yml` (SwiftLint strict + build/test sim no-signing + gitleaks) added 2026-06-21.
- [~] #74 Central Logger — `Shared/Logging/Logger+Subsystems.swift` (`enum Log`) added 2026-06-21. **Staged:** migrate inline `Logger(subsystem:category:)` literals to it.
- [~] #8 Layer boundary — SwiftLint `features_no_concrete_data` + `features_no_raw_color_init` rules added (severity warning) 2026-06-21. Promote to error after a Features audit; structural enforcement lands with ADR-0006 package split.

Build verified green (iPhone 17 Pro sim) after these additions.

### Infra/governance added 2026-06-21 (not in original 81-item list)
- `.github/workflows/ci.yml`, `.github/CODEOWNERS`, `.github/pull_request_template.md`
- `fastlane/Fastfile|Appfile|Matchfile` (test/beta/release lanes, match signing)
- `.xcode-version` (26.3 pin)
- `Documentation/decisions/` — ADR system: template + README + ADR-0001…0006
- `Documentation/threat-model.md` — STRIDE over the transfer flow

## P1 additions (Session 5)

| # | Item | Source |
|---|---|---|
| 52 | Replace `kSecUseOperationPrompt` (deprecated) with `LAContext` + `kSecUseAuthenticationContext` in `KeychainService.get`. Prompt string may be silently ignored on current iOS. | [07-Security/01-keychain](./07-Security/01-keychain.md) |
| 53 | `BiometricAuthenticator`: add unit tests by injecting a fake `LAContextProviding`. Test lockout at attempt 3, expiry at 30s, reset clears counter. | [07-Security/02-biometrics](./07-Security/02-biometrics.md) |
| 54 | Surface biometric enrollment-change detection: catch `.keychain(.authFailed)` on crypto key read, guide user through re-authentication. | [07-Security/02-biometrics](./07-Security/02-biometrics.md) |
| 55 | Wire server-issued challenge into `AppAttestService.prepare()`: `GET /attest/challenge` → pass nonce to `attestKey`. Upgrade `try?` assertion calls to `try` with explicit degraded-mode handling. | [07-Security/03-app-attest](./07-Security/03-app-attest.md) |
| 56 | Add server-side assertion verification path: `POST /assert` with `assertionData + clientDataHash`; server validates against Apple attestation cert. | [07-Security/03-app-attest](./07-Security/03-app-attest.md) |
| 57 | Add unit tests for `CertificatePinningValidator`: trust/reject/empty-set cases using constructed `SecCertificate` test fixtures. | [07-Security/05-certificate-pinning](./07-Security/05-certificate-pinning.md) |
| 58 | Redact or encrypt `AuditEvent.detail` PII (UPI IDs, amounts, account suffixes) before persistence. | [07-Security/06-audit-log](./07-Security/06-audit-log.md) |
| 59 | Add `since(date:)` or pagination to `AuditLogRepositorying` for history queries. | [07-Security/06-audit-log](./07-Security/06-audit-log.md) |
| 60 | Harden `APIClient` into the production-grade network client: inject auth headers/tokens, map transport failures into `VaultError`, and make live pinning consume the app-level configured SPKI hash set instead of an internal empty default. | [08-Networking/01-pinned-url-session](./08-Networking/01-pinned-url-session.md), [08-Networking/02-retry-policy](./08-Networking/02-retry-policy.md), [08-Networking/03-api-client-endpoints.md](./08-Networking/03-api-client-endpoints.md) |
| 61 | Add jitter to `RetryPolicy.delay(for:)` and add `shouldRetry(_:method:)` gate to exclude non-idempotent payment calls. | [08-Networking/02-retry-policy](./08-Networking/02-retry-policy.md) |

## P0 additions (Session 6)

| # | Item | Source |
|---|---|---|
| 62 | Transfer OTP is generated and verified locally — no server round-trip, no SMS. Replace `OTPUseCase` in Transfer with server-issued OTP (Firebase Phone Auth or backend endpoint) before real-money traffic. | [11-Features/04-transfer-flow](./11-Features/04-transfer-flow.md) |
| 63 | `TransferOTPViewModel.hintCode` exposes the OTP code to the UI. Remove entirely from ViewModel and View before any production build. | [11-Features/04-transfer-flow](./11-Features/04-transfer-flow.md) |
| 64 | `TransferConfirmViewModel.submitTransfer()` calls `submit.execute(request)` without biometric re-auth. Add `biometricAuthenticator.authenticate(reason:)` before execute — matching `PayViaUPIUseCase` pattern. | [11-Features/04-transfer-flow](./11-Features/04-transfer-flow.md) |
| 65 | `MockAuthUserStore` stores `AuthUser` as plaintext JSON in `UserDefaults`. Move to `KeychainService` with `.whenUnlockedThisDeviceOnly` protection. | [11-Features/01-auth](./11-Features/01-auth.md) |
| 66 | `MockTokenProvider.store(accessToken:refreshToken:)` is a no-op — tokens never persisted, never sent in API headers. Implement with `KeychainService` and wire to `URLSession` auth header before any real backend call. | [11-Features/01-auth](./11-Features/01-auth.md) |
| 67 | `PaymentConfiguration.Backend.isEnabled = false` in dev mode causes server-side Razorpay signature verification to be skipped. Make `isEnabled = true` unconditional in Release builds (fail-closed). | [11-Features/02-payment-razorpay](./11-Features/02-payment-razorpay.md) |

## P1 additions (Session 6)

| # | Item | Source |
|---|---|---|
| 68 | Implement `FirebaseSignInUseCase`, `FirebaseSignUpUseCase`, `FirebaseSocialAuthService` — Firebase SDK is linked but all auth is mock in current production builds. Wire via `AppContainer` launch-arg switch. | [11-Features/01-auth](./11-Features/01-auth.md) |
| 69 | `AuthTokens` has no `expiresAt: Date`. Add token expiry and a `RefreshTokenUseCase` before any authenticated API call. | [11-Features/01-auth](./11-Features/01-auth.md) |
| 70 | `PaymentViewModel.preparePaymentDetails()` hardcodes `customerEmail` and `customerPhone`. Pull from `UserProfileRepositorying.fetchCurrentProfile()`. | [11-Features/02-payment-razorpay](./11-Features/02-payment-razorpay.md) |
| 71 | Saved cards are hardcoded in-memory in `PaymentViewModel.loadSavedCards()`. Implement Keychain-backed token storage (no full PAN). | [11-Features/02-payment-razorpay](./11-Features/02-payment-razorpay.md) |
| 72 | `SettingsViewModel.exportAudit()` writes a CSV with plaintext `AuditEvent.detail` (may contain UPI IDs, account suffixes). Redact detail field before export. | [11-Features/05-other-features](./11-Features/05-other-features.md) |
| 73 | `RotateKeyUseCase` is called from `SettingsViewModel.rotate()` with no biometric re-auth (ROADMAP P0 #40 — already listed). Settings panel gives no friction. Add biometric gate in `SettingsViewModel.rotate()` as UI-layer defence. | [11-Features/05-other-features](./11-Features/05-other-features.md) |
| 74 | Add `static let payment` to `Logger+Subsystems.swift`; remove inline `Logger(subsystem:category:)` literals from `RazorpayManager` and `PaymentViewModel`. | [10-Observability/01-oslog-subsystems](./10-Observability/01-oslog-subsystems.md) |
| 75 | Add `OSSignposter` instrumentation spans around `LoadDashboardUseCase`, `SubmitTransferUseCase`, and `CryptoService.seal/open`. | [10-Observability/01-oslog-subsystems](./10-Observability/01-oslog-subsystems.md) |
| 76 | Wire notification-count badge: `homeCoordinator.unreadCount` → `.badge(count)` on Home tab item. | [11-Features/03-tabs-overview](./11-Features/03-tabs-overview.md) |
| 77 | Add `OTPUseCaseTests` — pure synchronous logic, no mock needed. Highest value / lowest effort next test. | [09-Testing/01-unit-tests-current](./09-Testing/01-unit-tests-current.md) |
| 78 | Add `.github/workflows/test.yml` CI matrix running `xcodebuild test` + SwiftLint on every PR. | [09-Testing/02-test-strategy](./09-Testing/02-test-strategy.md) |

## P2 additions (Session 6)

| # | Item | Source |
|---|---|---|
| 79 | Add launch arg `-skipOnboarding` for UI test runs so testers bypass first-run carousel programmatically. | [11-Features/05-other-features](./11-Features/05-other-features.md) |

## P0 additions (Session 7)

| # | Item | Source |
|---|---|---|
| 80 | `APIClient.requestVoid(_:)` currently decodes an `EmptyResponse`, so successful live endpoints that return `204 No Content` will fail. Treat empty 2xx bodies as success explicitly. | [08-Networking/03-api-client-endpoints.md](./08-Networking/03-api-client-endpoints.md) |

## P1 additions (Session 7)

| # | Item | Source |
|---|---|---|
| 81 | `Live*Repository` implementations decode backend JSON directly into Domain entities and encode Domain values directly as request bodies. Add DTO/mapping layer so API schema changes do not leak into `Domain/`. | [06-Data-Layer/04-live-repositories.md](./06-Data-Layer/04-live-repositories.md), [08-Networking/03-api-client-endpoints.md](./08-Networking/03-api-client-endpoints.md) |
