---
status: living
last-updated: 2026-05-01
covers: 90c68dc
---

# Documentation Progress Tracker

Status legend: `[ ]` pending — `[~]` partial — `[x]` done.

Read this file first when resuming. Then read [`HANDOFF.md`](./HANDOFF.md).

## Sessions

- [x] **Session 1** — Plan only. Plan file at `~/.claude/plans/i-want-you-to-replicated-kazoo.md`. (2026-04-27, commit 848a2ce.)
- [x] **Session 2** — Foundation: Overview + Architecture + ROADMAP skeleton. (2026-04-27, commit 848a2ce.)
- [x] **Session 3** — Swift Language + Concurrency + SwiftUI. (2026-04-28, commit 848a2ce.)
- [x] **Session 4** — Domain + Data layers. (2026-04-28, commit 848a2ce.)
- [x] **Session 5** — Security + Networking. (2026-04-28, commit 848a2ce.)
- [x] **Session 6** — Testing + Observability + Features + final ROADMAP. (2026-04-28, commit 848a2ce.)
- [x] **Session 7** — Live API slice: API client, endpoints, live repositories, tracker updates. (2026-05-01, commit 90c68dc.)

## Per-doc checklist

### 00-Overview
- [x] `01-project-overview.md` — 2026-04-27 — covers scope, what's real vs mock, surface area, goals/non-goals.
- [x] `02-folder-structure.md` — 2026-04-27 — every folder explained, layer rule diagram.

### 01-Architecture
- [x] `01-clean-architecture.md` — 2026-04-27 — three rings, dependency rule, FinVault slice.
- [x] `02-mvvm-coordinator.md` — 2026-04-27 — coordinator hierarchy, VM-coordinator wiring, anatomy.
- [x] `03-dependency-injection.md` — 2026-05-01 — `AppContainer` `lazy var` + `make…()` factories + launch/env switches for mock-vs-live repo wiring.
- [x] `04-navigation.md` — 2026-04-27 — one stack per tab, sheets, scene-phase gate.

### 02-Swift-Language *(Session 3)*
- [x] `01-swift-essentials.md` — 2026-04-28 — value/ref, `any` vs `some`, generics, protocols, `Sendable`.
- [x] `02-error-handling.md` — 2026-04-28 — `VaultError` 13-domain tree, boundary mapping, no `Result`.

### 03-Concurrency *(Session 3)*
- [x] `01-async-await.md` — 2026-04-28 — `SubmitTransferUseCase` worked example, `async let` gap.
- [x] `02-mainactor-actors.md` — 2026-04-28 — `@MainActor` UI side, `actor SecureStoreActor` persistence side.
- [x] `03-task-cancellation.md` — 2026-04-28 — `.task` auto-cancel, `Task.checkCancellation()` gap.

### 04-SwiftUI *(Session 3)*
- [x] `01-observable-pattern.md` — 2026-04-28 — `@Observable` + `@Bindable` + `@Environment(_.self)` + `@State` ownership.
- [x] `02-navigation-stack.md` — 2026-04-28 — path binding, `navigationDestination(for:)`, `.sheet(item:)`.
- [x] `03-environment-injection.md` — 2026-04-28 — environment vs `AppContainer` decision rule.
- [x] `04-design-system.md` — 2026-04-28 — Fin tokens, components, monochrome placeholder gaps.

### 05-Domain-Layer *(Session 4)*
- [x] `01-entities.md` — 2026-05-01 — 13 entity files, widespread `Codable` adoption for live decode, `Sendable`/`let`-only convention, `MaskedIdentifier` redaction gap.
- [x] `02-repository-protocols.md` — 2026-04-28 — 21 `*Repositorying` protocols grouped by area, `any *Repositorying` existential pattern, real-impl swap path (P0 #1).
- [x] `03-use-cases.md` — 2026-04-28 — 36 use cases grouped by gating tier, gating gaps surfaced (Recharge/RequestMoney/RotateKey).

### 06-Data-Layer *(Session 4)*
- [x] `01-mock-repositories.md` — 2026-05-01 — 21 Mocks, three isolation patterns, now coexisting with the Session 7 `Live*Repository` layer.
- [x] `02-secure-store-actor.md` — 2026-04-28 — actor anatomy, atomic transfer, audit log, `reEncryptAll()` no-op, in-memory-only persistence gap.
- [x] `03-fixtures-demo-seed.md` — 2026-04-28 — `DemoSeed.make()` shape, sine-wobbled time-series, scattered inline fixtures, `-resetSeed` proposal.
- [x] `04-live-repositories.md` — 2026-05-01 — 15 `Live*Repository` impls, `AppContainer` live switch, partial migration gaps, direct Domain decode coupling.

### 07-Security *(Session 5)*
- [x] `01-keychain.md` — 2026-04-28 — protocol, protection tiers, kSecAttrAccessControl, tests.
- [x] `02-biometrics.md` — 2026-04-28 — LAContext, BiometricAvailability, custom lockout, stub modes.
- [x] `03-app-attest.md` — 2026-04-28 — DCAppAttestService lifecycle, local-challenge gap, try? swallow.
- [x] `04-cryptokit.md` — 2026-04-28 — AES-GCM seal/open, key in Keychain, rotateKey gap, 5 tests.
- [x] `05-certificate-pinning.md` — 2026-04-28 — SPKI SHA-256, PinnedURLSessionDelegate, empty-pin P0.
- [x] `06-audit-log.md` — 2026-04-28 — 32 Kind cases, MockAuditLogRepository, 200-cap, PII in detail.

### 08-Networking *(Session 5)*
- [x] `01-pinned-url-session.md` — 2026-05-01 — delegate wiring, now consumed by `APIClient` live mode, with split pin-configuration gap.
- [x] `02-retry-policy.md` — 2026-04-28 — exponential backoff, no call site, idempotency concern.
- [x] `03-api-client-endpoints.md` — 2026-05-01 — `APIClient` actor, endpoint DSL, mock JSON path, live retry path, `requestVoid`/204 gap.

### 09-Testing *(Session 6)*
- [x] `01-unit-tests-current.md` — 2026-04-28 — 5 Swift Testing suites, ~20 tests, coverage gaps mapped.
- [x] `02-test-strategy.md` — 2026-04-28 — test pyramid, framework choice, CI plan, testing patterns.

### 10-Observability *(Session 6)*
- [x] `01-oslog-subsystems.md` — 2026-04-28 — 5+1 categories, privacy labels, inline `payment` gap.

### 11-Features *(Session 6)*
- [x] `01-auth.md` — 2026-04-28 — full auth domain, AuthViewModelFactory, all-mock impls, UserDefaults token gap.
- [x] `02-payment-razorpay.md` — 2026-04-28 — 6 payment methods, RazorpayManager, dev-mode signature bypass, hardcoded PII.
- [x] `03-tabs-overview.md` — 2026-04-28 — 5 tabs, per-tab coordinator, deep-link gap, no badge wiring.
- [x] `04-transfer-flow.md` — 2026-04-28 — 4-step coordinator flow, local OTP, no biometric gate on submit.
- [x] `05-other-features.md` — 2026-04-28 — Splash/Onboarding/Unlock/Dashboard/Settings/AccountsTab.

### Trackers
- [x] `README.md` — index + how to read.
- [x] `ROADMAP.md` — P0/P1/P2 source of truth; updated through Session 7 (81 items).
- [x] `PROGRESS.md` — this file.
- [x] `HANDOFF.md` — rolling resume context for the documentation set.

## Feature → docs reverse index (maintenance mode)

When a feature changes, update the docs in its row.

| Feature / area | Docs to touch |
|---|---|
| New use case | `05-Domain-Layer/03-use-cases.md` change-log + `ROADMAP.md` review |
| New repository protocol + impl | `05-Domain-Layer/02-repository-protocols.md`, `06-Data-Layer/01-mock-repositories.md` |
| Live API / endpoint / repository change | `08-Networking/03-api-client-endpoints.md`, `06-Data-Layer/04-live-repositories.md`, `ROADMAP.md` review |
| New security primitive | new file under `07-Security/`, indexed in `README.md` |
| New tab or coordinator | `01-Architecture/04-navigation.md` change-log, `11-Features/03-tabs-overview.md` |
| New design token / component | `04-SwiftUI/04-design-system.md` change-log |
| Auth flow change | `11-Features/01-auth.md` change-log |
| Payment flow change | `11-Features/02-payment-razorpay.md` change-log |
| Re-auth / scene policy change | `01-Architecture/04-navigation.md` |
| Logger subsystem change | `10-Observability/01-oslog-subsystems.md` |
