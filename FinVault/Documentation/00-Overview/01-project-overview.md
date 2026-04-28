---
status: stable
last-updated: 2026-04-27
covers: 848a2ce
---

# Project Overview

> **TL;DR** — FinVault is a portfolio-grade iOS reference app modeling a regulated fintech "super-app" (banking, wealth, payments, travel, profile). It is intentionally backend-less — every repository is a mock — but every security-sensitive code path uses real Apple frameworks (Keychain, LocalAuthentication, App Attest, CryptoKit, pinned URLSession). The point is to demonstrate senior iOS architecture decisions cleanly, not to ship a real bank.

## Concept

FinVault is a single-target SwiftUI app on iOS 17+ that exercises the patterns a regulated-app engineer must know:

- Clean Architecture with explicit Domain / Data / Presentation layers.
- MVVM with a Coordinator hierarchy (App → RootTab → per-tab coordinators).
- The new Swift Observation system (`@Observable` + `@Bindable`), no `ObservableObject`.
- Strict concurrency: `@MainActor` UI/coordinator layer, `actor` for secure persistence, `async/await` everywhere.
- Real Apple security stack wired end-to-end with stub adapters for tests.
- Typed, exhaustive error model ([`VaultError`](../../FinVault/FinVault/Domain/Errors/VaultError.swift)) covering 13 failure domains.
- `OSLog` with five subsystem categories.
- Apple-only — no third-party runtime dependencies.

## Why it exists (design constraints)

| Constraint | Reason |
|---|---|
| iOS 17+ minimum | Lets us use `@Observable` macro, `NavigationStack(path:)`, `.task`, `.scenePhase`. Avoids Combine + `ObservableObject` legacy. |
| Apple-only | Demonstrates platform mastery; eliminates supply-chain risk discussion in interviews. |
| Single Xcode target (today) | Keeps onboarding trivial. SPM modularization is a planned P1 item, see [`ROADMAP.md`](../ROADMAP.md). |
| All-mock repositories | Lets every flow run end-to-end on a sim with deterministic state, while keeping the real security & networking primitives wired. |
| Clean Architecture | Each layer is independently testable; security primitives are protocol-injected so tests can substitute stubs. |

## What's actually wired (real, not mock)

- [`KeychainService`](../../FinVault/FinVault/Data/Security/KeychainService.swift) — real `SecItem*` calls with access-control flags.
- [`BiometricAuthenticator`](../../FinVault/FinVault/Data/Security/BiometricAuthenticator.swift) — real `LAContext` evaluation; stubbed via launch-arg switches `-fakeBiometricSuccess` / `-fakeBiometricFailure` for UI tests.
- [`AppAttestService`](../../FinVault/FinVault/Data/Security/AppAttestService.swift) — real `DCAppAttestService` integration; stubbed in UI-test mode.
- [`CryptoService`](../../FinVault/FinVault/Data/Security/CryptoService.swift) — CryptoKit AES-GCM seal/open, key stored in Keychain.
- [`CertificatePinningValidator`](../../FinVault/FinVault/Data/Networking/CertificatePinningValidator.swift) + [`PinnedURLSessionDelegate`](../../FinVault/FinVault/Data/Networking/PinnedURLSessionDelegate.swift) — real SPKI hash validation. **⚠️ Currently initialized with empty pin list in `AppContainer:31` — see ROADMAP P0.**
- [`SecureStoreActor`](../../FinVault/FinVault/Data/Persistence/SecureStoreActor.swift) — actor-isolated wrapper that seals every persisted record before disk write.

## What's intentionally fake

- 19 `Mock*Repository` types under [`Data/Repositories/`](../../FinVault/FinVault/Data/Repositories/) — return seeded fixtures from [`DemoSeed.swift`](../../FinVault/FinVault/Data/Fixtures/DemoSeed.swift) and JSON files.
- Auth flows under [`Features/Auth/`](../../FinVault/FinVault/Features/Auth/) use `MockSignInUseCase`, `MockSocialAuthService`, etc. The view-layer integration with Firebase / Razorpay / Google Sign-In SDKs is real (per recent commits `2144fce`, `825c9e2`, `467cf4b`) but the auth use-case layer remains mock.

## Surface area

- **Routes**: 5 root routes (splash, onboarding, auth, unlock, tabs) + one sheet (transfer). Per-tab coordinators own their own route enums.
- **Tabs**: Home, Wealth, Transactions, Accounts, Profile (see [`Features/RootTab/TabID.swift`](../../FinVault/FinVault/Features/RootTab/TabID.swift)).
- **Use cases**: 25+ in [`Domain/UseCases/`](../../FinVault/FinVault/Domain/UseCases/).
- **Repositories**: 19 protocols in [`Domain/Repositories/`](../../FinVault/FinVault/Domain/Repositories/).
- **Entities**: 13 in [`Domain/Entities/`](../../FinVault/FinVault/Domain/Entities/) including `Money` value type with mixed-currency precondition.
- **Tests**: 4 unit-test files (security + domain), 2 UI-test files. See `ROADMAP.md` P1.

## Goals & non-goals

**Goals.** Demonstrate (1) senior architecture decisions, (2) regulated-app security primitives, (3) testable boundaries, (4) clean concurrency.

**Non-goals.** Ship a real bank. Compete with Razorpay/PhonePe UX. Cover every iOS API.

## TODO (production gaps from this doc)

- Wire a real backend client behind every `Mock*Repository` (P0).
- Populate cert-pinning SPKI list (P0).
- Add CI workflow + SwiftLint gate (P1).

## See also

- [`02-folder-structure.md`](./02-folder-structure.md) — every folder explained.
- [`Requirement/00-product-overview.md`](../../../Requirement/00-product-overview.md) — original product spec.
- [`Requirement/01-architecture-delta.md`](../../../Requirement/01-architecture-delta.md) — tab-architecture spec this code implements.
