# FinVault — Case Study

*How a senior iOS engineer builds a regulated-fintech app where every security claim links to
running code — and ships it with an AI-agent workflow.*

**Published:** https://claude.ai/code/artifact/69ee29d1-d830-42b0-876e-f5f0d21369da
**Last verified against the repo:** 2026-08-26

> Numbers below are measured, not estimated: 342 Swift files / 31,777 LOC, 17 feature modules,
> 94 tests, 5 Edge Functions, 10 SQL migrations, 0 third-party runtime deps in the app target.

---

## 1. The problem

Fintech founders and neobank CTOs can't tell from a résumé whether an iOS engineer has shipped
software where a **security review**, not a designer, is the gate. The usual portfolio answer is a
beautiful dashboard over hardcoded JSON — proves taste, proves nothing about Keychain ACLs,
attestation, pinning, or what happens when a transfer fails halfway.

**Brief:** a repo a reviewer can audit in 60 seconds and conclude *"this person has shipped
regulated apps."* Every README claim opens a file that actually runs.

**Non-goals (deliberate):** real money, real PII, licensing, vendor/AA integrations.

## 2. Architecture — protocols at every seam

MVVM + Coordinator over clean layering. Views bind to `@Observable @MainActor` view models;
coordinators own navigation *and* DI, so no view builds its own service. Every cross-layer boundary
(View → ViewModel → Use Case → Repository) is a `protocol`.

**The payoff was the migration.** v1 read bundled JSON fixtures. It now runs on live Supabase
Postgres — RLS, GoTrue auth, Deno Edge Functions for anything that moves money.
**15 repositories swapped implementation; zero view models changed.**

Same seam = fast deterministic tests (in-memory stubs, no network).

**Typed errors:** one `VaultError` end-to-end. No stringly-typed failures, no silent `try?`. Each
layer maps foreign errors (SecurityKit / GoTrue / Postgres) at its own boundary.

```
Features/        SwiftUI views — declarative, no logic
ViewModels       @Observable @MainActor — state + intent
Coordinators     navigation + DI wiring
Domain/          use cases — business rules, protocol-injected
Data/            15 repositories → Supabase REST + GoTrue
Edge Functions   transfer · pay-bill · verify-app-attest · delete-account · ai-analyze
iOSKit (SPM)     SecurityKit · NetworkingKit · ThemeKit
```

## 3. Security — claims + exact wiring state

| Concern | Implementation | State |
|---|---|---|
| Biometric unlock | LocalAuthentication, passcode fallback, 3-strike lockout → audit entry | Live |
| Encrypted storage | `SecurityKit/KeychainService` — access-control flags | Live |
| Symmetric crypto | `SecurityKit/CryptoService` (CryptoKit) | Live |
| Row-level security | Postgres RLS — a session reads only its own rows | Live |
| Server-side money | Edge Function `transfer`; client cannot post a ledger entry | Live |
| Account deletion | Edge Function `delete-account` — audit + hard delete (Apple 5.1.1(v)) | Live |
| Leakage defence | Scene-phase blur; reveal-PAN behind biometric re-auth | Live |
| Certificate pinning | `NetworkingKit/CertificatePinningValidator` + pinned `URLSession` injected across REST/auth/AI — SPKI set empty, fails **open** by design | Wired, not activated |
| Device attestation | DCAppAttest keygen + assertion, `verify-app-attest` deployed — enforcement off until entitlements ship | Wired, not activated |

**Why pinning ships off:** an empty hash set with the delegate attached rejects *every* TLS
challenge — total outage shipped as a security feature. Activation trap worth writing down: the
validator hashes raw key bytes from `SecKeyCopyExternalRepresentation`, **not** the DER
SubjectPublicKeyInfo — the standard `openssl … -pubin -outform der | dgst -sha256` pipeline yields
a hash that can never match. Capture on-device against the live chain.

App Store readiness: `PrivacyInfo.xcprivacy` declares 7 linked-to-user data types, 0 tracking
domains, CA92.1 required-reason API.

## 4. Design system

Token layer (`FinColors`, `FinTypography`, `FinSpacing`/`FinRadius`) + components (`FinCard`,
`FinAmountText`, `FinDeltaPill`, `FinEmptyState`). Governing rule: **no raw colors or fonts in
`Features/`**. One accent (`#2E50E6` / `#7C93FF` dark). Gain/loss only on numbers, deltas, status
dots — never fills. Motion gated on Reduce Motion. Enforced as a review gate *and* encoded as a
reusable Claude skill, so it survives feature #12, not just #2.

Screenshots are generated deterministically by the UI-test target (light + dark), so marketing
assets never drift from the build. Five seeded personas exercise distinct UX pressure: rich,
multi-account business, student (the empty state), retiree, heavy spender.

## 5. Method — architect human, typing delegated

Tightly-scoped agent sessions, written TODO hand-off per session so context survives, project
conventions captured as skills so they're never re-derived, token budget tracked per task.
Architecture, security judgement and ship/don't-ship calls stayed human.

Measurable result: 31.7k LOC + a full backend migration + a documented ship checklist, at
side-hustle hours. Honest result: the workflow amplifies whoever drives it — the pinning trap
above was caught by knowing where to look, not by the agent.

## 6. Open work (each with its blocker)

- **Pinning activation** — one-time on-device SPKI capture (leaf + intermediate for rotation).
- **App Attest enforcement** — entitlements file wired via `CODE_SIGN_ENTITLEMENTS`; synchronized
  folders do not wire it.
- **First-run experience** — personas have data, a real signup lands on empty tables. Blocked on a
  product call: manual entry vs statement import. Statement import is half-built and wins.
- **Observability** — structured `os_log` + MetricKit + user-facing audit-log screen
  (`audit_events` already populates). No third-party SDK.
- **Push** — deliberately blocked: FCM adds Firebase to a zero-dep app target; server-side APNs
  HTTP/2 keeps the client clean. Decision pending, not oversight.

Full checklist with traps: [SHIP_PathA.md](../../../SHIP_PathA.md).

## 7. Outcome

Flagship flow that feels shipped: App Attest gate → biometric unlock → source/destination → amount
+ memo → review with biometric re-auth + 6-digit OTP → server-side posting → balances and audit log
update, haptic on success. Empty/loading/error on every screen on that path. Dynamic Type,
VoiceOver, light + dark.

Behind it: a security layer that's auditable rather than asserted, layering that survived a full
backend swap without view-model churn, and a written record of what's still switched off and why.

> The claim was never "this is a bank." It's that the seams are in the right places, and you can check.

---

*Reference/portfolio project. No real money, accounts, or PII.*
