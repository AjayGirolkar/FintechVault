# FintechVault — Requirements

> **FintechVault** — a reference iOS app demonstrating regulated-app patterns for fintech: biometric auth, secure storage, device attestation, and audit-grade architecture. Built by a senior iOS engineer with 11+ years in banking/fintech (HSBC, TIAA).

---

## 1. Product overview

FintechVault is a portfolio-grade iOS demo app that showcases how a regulated fintech client (neobank, wealth, trading) should be architected on iOS 17+. It simulates a multi-account vault with biometric unlock, encrypted local storage, device attestation, certificate-pinned networking, and an MFA-gated fund-transfer flow. No real money, no real PII, no real backend — but every security-sensitive code path is genuinely wired (LocalAuthentication, Keychain, App Attest, CryptoKit, pinned URLSession) so a reviewer can audit real implementations rather than stubs. The app is SwiftUI-first, MVVM + Coordinator, protocol-injected, and fully testable.

---

## 2. Target audience & success criteria

**Audience:** Fintech founders, neobank CTOs, wealth/trading-app hiring managers evaluating the repo on Upwork / Arc.dev / Contra / Toptal.

**60-second reviewer test:** After reading the README and watching the demo GIF, the reviewer thinks *"This person has shipped regulated apps before."*

**Measurable success criteria:**

| # | Criterion | Signal |
|---|-----------|--------|
| S1 | Repo is scannable in 60s | Hero blurb + GIF + architecture diagram above the fold |
| S2 | Security claims are verifiable | Direct file links in README to `KeychainService`, `CertificatePinningValidator`, `AppAttestService`, `CryptoService` |
| S3 | Build is installable without friction | Public TestFlight invite link, works on first try |
| S4 | Code reads like senior work | Zero `print`, zero force-unwraps in production code, typed errors, protocol DI, ≥70% coverage on the security layer |
| S5 | The flagship flow feels like a shipped product | Haptics, empty/loading/error states, Dynamic Type, dark mode, VoiceOver labels |

---

## 3. Constraints

- **Time budget: 18 hours total** across ~1 week, side-hustle pace. Anything that can't fit is cut and listed under §12 *Out of scope*.
- **Depth = workable demo, not MVP.** 3–5 polished screens; exactly one flagship flow is App-Store quality; all other screens compile, navigate, and look intentional.
- **No real backend, no real money, no real PII.** Accounts/transfers are mocked. Network layer is real but hits bundled JSON fixtures or `mockapi.io` so URLSession + pinning code is exercisable.
- **No third-party runtime dependencies.** Apple frameworks only. SwiftLint is allowed dev-time. Any exception must be justified inline in this doc.
- **iOS 17+**, Swift 5.9+, Xcode 15+. SwiftUI-first; UIKit only where SwiftUI is still weak.
- **Must ship to public TestFlight** with an open invite link. Bundle ID, provisioning, App Store Connect metadata planned below (§11).

---

## 4. Flagship flow (step-by-step)

The single end-to-end polished path. Every screen on this flow is pixel-complete with empty/loading/error states, haptics, Dynamic Type, VoiceOver, light+dark mode.

1. **Launch** → splash (≤ 800 ms) while App Attest key is generated/loaded and the attestation call is made against a stubbed verifier.
2. **Biometric unlock** → Face ID / Touch ID prompt; passcode fallback via `LAPolicy.deviceOwnerAuthentication`; 3 failed attempts → 30-second lockout + audit-log entry.
3. **Dashboard** → greeting, 3 account cards (Checking / Savings / Investment), 30-day Swift Charts balance trend with scrubbing, primary **Transfer** CTA.
4. **Transfer → step 1 (source/destination)** → segmented picker for source, list for destination, validation prevents same-account transfer.
5. **Transfer → step 2 (amount + memo)** → currency-formatted amount field, inline validation (≤ source balance, > 0), optional memo (≤ 80 chars).
6. **Transfer → step 3 (review + MFA)** → summary card, biometric re-auth, then a 6-digit OTP displayed on-screen for demo purposes with a "copy to field" affordance; wrong OTP → shake + error state.
7. **Success** → success animation (`SF Symbols` + spring), haptic `.success`, auto-dismiss to dashboard after 1.8 s.
8. **Dashboard reflects new balances**, new transaction appears at the top of the source account's detail, new audit-log entry recorded.

**Cancel/abort** is available at every step and returns the user cleanly to the dashboard with no partial state.

---

## 5. Screen-by-screen spec

### 5.1 Splash + App Attest gate
- **Purpose:** generate/load attestation key, call stubbed verifier, route onward.
- **Inputs:** none. **Outputs:** `AttestationResult` → routes to Onboarding (first-run) or Unlock.
- **States:** attesting, attested, failed (degraded mode with banner).
- **Edge cases:** simulator / unsupported device → skip with a logged warning, not a crash.

### 5.2 Onboarding (first-run only)
- **Purpose:** set expectations on privacy + biometrics.
- 3 SwiftUI pages: *Privacy Promise*, *What Biometrics Unlock*, *Enable Face ID / Touch ID*.
- **Outputs:** `UserDefaults` flag `hasCompletedOnboarding = true`; biometric enrolment attempt.
- **Edge cases:** user declines biometrics → app still works, unlock screen requires passcode fallback only.

### 5.3 Biometric unlock
- **Purpose:** gate every foreground entry.
- **Inputs:** biometry availability from `LAContext`.
- **States:** idle, prompting, success, failed (retry), locked-out (30 s countdown).
- **Edge cases:** biometry not enrolled → passcode fallback; biometry locked by OS → show guidance; app backgrounded mid-prompt → re-prompt on return.

### 5.4 Dashboard
- **Purpose:** at-a-glance net position + flagship CTA.
- **Inputs:** `[Account]` from `AccountsRepository`, `[BalancePoint]` for chart.
- **Outputs:** navigation to Account Detail, Transfer, Settings.
- **States:** loading (skeletons), loaded, empty (first-run mock has accounts so rarely hit), error (retry).
- **Edge cases:** chart with < 2 points → show "Not enough history yet" copy instead of a broken line.

### 5.5 Account detail
- **Purpose:** per-account balance + 10 mock transactions + per-day balance via chart scrub.
- **States:** loading, loaded, empty transactions.
- **Edge cases:** very long merchant names truncate with tail ellipsis; negative balances render in semantic red.

### 5.6 Transfer flow (modal, 3 sub-screens)
- Covered in §4. Enforces:
  - amount > 0 and ≤ source balance
  - source ≠ destination
  - biometric re-auth required even if app was unlocked < 1 min ago (regulated-app signal)
  - OTP has 60 s TTL; expired OTP regenerates with a visible countdown
- **Edge cases:** network-less mode still completes (writes mutate in-memory + encrypted local store).

### 5.7 Settings
- Toggle biometric unlock.
- **Rotate keychain key** (demo button) — generates a new CryptoKit symmetric key, re-encrypts persisted fixtures, writes an audit-log entry.
- **Security audit log** — last 20 events (login, unlock, transfer, key rotation, failed biometric). Timestamp + event type + outcome.
- **About / architecture** — deep-links to the `docs/ARCHITECTURE.md` URL on GitHub.
- **Logout** — clears in-memory session, returns to unlock screen.

---

## 6. iOS frameworks

| Framework | Where used | Proves what to a reviewer | Fallback |
|---|---|---|---|
| **LocalAuthentication** | `BiometricAuthenticator` (unlock + transfer MFA) | Knows `LAPolicy.deviceOwnerAuthenticationWithBiometrics`, passcode fallback, error-code handling, re-auth-for-sensitive-ops pattern | `LAContext.canEvaluatePolicy` false → passcode-only fallback; simulator → mocked success path behind `BiometricAuthenticating` protocol |
| **Keychain Services** | `KeychainService` (session token, encryption-key envelope) | `kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly`, biometric-gated items via `SecAccessControl`, proper `errSecItemNotFound` vs. `errSecAuthFailed` handling | None needed; keychain is always available. Tests substitute an in-memory conforming mock. |
| **App Attest / DeviceCheck** | `AppAttestService` on cold launch | Understands `DCAppAttestService`, key generation, attestation, assertion, server-side verification envelope | Unsupported device/simulator → logged warning, "degraded-trust" banner, feature-parity preserved; prod-server verification flow documented in `docs/SECURITY.md` |
| **Swift Concurrency** | Every repository, use case, service; `actor SecureStorage` | `async/await`, actor isolation for shared mutable security state, structured cancellation on `.task`/`.onDisappear` | N/A — baseline since iOS 15 |
| **Swift Charts** | Dashboard balance trend + account-detail scrub | Interactive charts with `ChartProxy`, `chartOverlay` scrubbing, accessibility | iOS 17+ guaranteed; no fallback needed |
| **URLSession + cert pinning** | `PinnedURLSessionDelegate` via `urlSession(_:didReceive:completionHandler:)` | SHA-256 SPKI pinning, proper `URLAuthenticationChallenge` handling, not a naive `SecTrustEvaluate` bypass | If no network, the `MockAccountsRepository` is used; pinning code path is unit-tested independently via injected `SecTrust` fixture |
| **CryptoKit** | `CryptoService` — AES-GCM for persisted fixtures; key stored in Keychain | `SymmetricKey`, `AES.GCM.seal/open`, nonce handling, authenticated encryption | N/A — baseline since iOS 13 |
| **XCTest / XCUITest** | Unit tests on security layer; one UI test on flagship | Coverage culture; simulator-only CI-friendly test suite; protocol substitution for biometric/attestation | — |

---

## 7. Architecture decisions

### 7.1 Layered diagram

```mermaid
flowchart TD
    subgraph Presentation["Presentation Layer"]
        V[SwiftUI Views]
        VM[ViewModels - @Observable]
        C[Coordinators]
    end

    subgraph Domain["Domain Layer"]
        UC[Use Cases]
        E[Entities]
        P[Repository Protocols]
    end

    subgraph Data["Data Layer"]
        R[Repositories]
        N[Networking - Pinned URLSession]
        K[KeychainService]
        CR[CryptoService]
        FX[JSON Fixtures]
        AA[AppAttestService]
    end

    V --> VM
    VM --> C
    VM --> UC
    UC --> P
    R -.implements.-> P
    R --> N
    R --> K
    R --> CR
    R --> FX
    R --> AA

    classDef pres fill:#e3f2fd,stroke:#1976d2
    classDef dom fill:#f3e5f5,stroke:#7b1fa2
    classDef dat fill:#e8f5e9,stroke:#388e3c
    class V,VM,C pres
    class UC,E,P dom
    class R,N,K,CR,FX,AA dat
```

### 7.2 Decisions & rationale

| Decision | Rationale (one line) |
|---|---|
| **MVVM + Coordinator** | Separates navigation from state; coordinators are the only things that know about `NavigationStack`, VMs stay testable and platform-agnostic. |
| **Clean layering (Domain / Data / Presentation)** | Makes the dependency rule explicit: Domain imports nothing, Data implements Domain protocols, Presentation calls Domain. Reviewers scan this in seconds. |
| **Protocol-based DI, hand-rolled ~50 LOC container** | Zero runtime dependencies, but every collaborator is substitutable in tests. No Swinject / Factory needed for this size. |
| **Single target with module-shaped folders, SPM split only if < 2 hrs** | SPM modularisation is high-signal but a time sink; fold structure preserves the signal without burning the budget. |
| **Typed `VaultError` enum** | Surfaces through an `ErrorView` with retry affordance; no opaque `Error` bubbling into Views. |
| **`os.Logger` per layer with subsystem + category, zero `print`** | Production-grade diagnostics; shows reviewer that logging was a design choice, not an afterthought. |
| **`@Observable` over `ObservableObject`** | iOS 17+ target makes the Observation macro the correct modern default; less boilerplate, sharper diffs. |
| **SwiftData for the encrypted-at-rest transaction/audit store** | Native, iOS 17+ aligned, simpler than Core Data for a demo, still demonstrates persistence. Encryption sits *above* SwiftData via CryptoKit on the value side. |
| **Singletons banned except `Logger`** | Logger is stateless-ish and ubiquitous; everything else is injected. |

---

## 8. Security model

### 8.1 Threat model (what this demo defends against)

| Threat | Mitigation in this app |
|---|---|
| **Device loss / casual attacker** | Biometric unlock on every foreground; `kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly`; keychain items scoped to device; 3-strike lockout. |
| **Jailbreak / local data dump** | AES-GCM encryption of persisted fixtures + SwiftData-stored transactions; encryption key stored in Keychain with biometric ACL; no plaintext secrets on disk. |
| **Network MITM / hostile Wi-Fi** | Certificate (SPKI) pinning in `PinnedURLSessionDelegate`; pin-rotation plan documented in `docs/SECURITY.md`. |
| **App impersonation / re-signed binaries** | App Attest on first launch, assertion on sensitive ops (documented server flow, stubbed verifier in demo). |
| **Over-the-shoulder / screenshot leakage** | Blur overlay on `scenePhase != .active`; sensitive amounts hidden behind a tap-to-reveal in Settings (stretch). |
| **Replay of sensitive actions** | Biometric re-auth required for every transfer, regardless of unlock recency; OTP has 60 s TTL. |

### 8.2 What a production rollout would add (documented in `docs/SECURITY.md`, not built)

- Real App Attest server verification + assertion on every privileged API call.
- Backend-driven pin rotation (pin set + pin backup + soft-fail telemetry before hard-fail cutover).
- Jailbreak heuristics (`sysctl` checks, suspicious-path probes) — noted but deliberately not shipped in demo as they invite false positives.
- Secure enclave-backed signing keys for request signing.
- Remote kill-switch + forced-logout via silent push.
- PII tokenization, field-level encryption at API boundary, DLP scan on logs.

---

## 9. Mock data & persistence

- **Fixtures:** `Data/Fixtures/accounts.json`, `Data/Fixtures/transactions.json`, `Data/Fixtures/balance_history.json`. Bundled in the app target.
- **Repository protocols:**
  - `AccountsRepository` — implementations: `MockAccountsRepository` (fixtures), `RemoteAccountsRepository` (mock API, flag-gated via launch argument `-useRemoteRepo`).
  - `TransactionsRepository`, `AuditLogRepository` — same pattern.
- **Transfer persistence:** transfers mutate an in-memory store during the session and are persisted via SwiftData. Each persisted record is AES-GCM sealed by `CryptoService` using a symmetric key held in Keychain (biometric-ACL-gated for read).
- **Audit log:** append-only, capped at 200 entries (last 20 shown in Settings), persisted via the same encrypted SwiftData store.
- **Reset:** long-press the app icon → "Reset demo data" shortcut (if time permits; otherwise a button in Settings). Wipes SwiftData store + Keychain items + regenerates fixtures on next launch.

---

## 10. Testing plan

| Area | Type | What's covered | Target |
|---|---|---|---|
| `KeychainService` | Unit | add / read / update / delete, biometric-ACL item creation, duplicate-item handling, not-found error mapping | ≥ 70% of security layer combined |
| `BiometricAuthenticator` | Unit | available / unavailable / fallback-to-passcode / lockout paths via injected `LAContextProviding` mock | — |
| `CryptoService` | Unit | AES-GCM round-trip, tampered-ciphertext rejection, nonce uniqueness, key rotation | — |
| `CertificatePinningValidator` | Unit | pin match, pin mismatch, malformed cert chain, leaf-vs-intermediate handling — using fixture `SecCertificate` data | — |
| `TransferUseCase` | Unit | happy path, same-account rejection, over-balance rejection, OTP-expiry, audit-log side effect | — |
| **Flagship flow** | XCUITest | Unlock → dashboard → transfer → review → success → dashboard balances updated. Biometric + App Attest faked via protocol-substituted test doubles behind launch arguments `-uiTest -fakeBiometricSuccess`. | 1 test |

**CI-friendly:** all tests run on a stock iOS 17 simulator; no physical-device requirement. Coverage is exported from Xcode and the `.xcresult` summary linked in the README.

---

## 11. Deliverables / Definition of Done

- [ ] Public GitHub repo with clean commit history (atomic, meaningful messages, no `wip`/`fix` noise).
- [ ] `README.md` containing: problem framing, architecture diagram (Mermaid), key design decisions (bulleted), 6–8 screenshots, TestFlight invite link, run instructions, hero blurb verbatim from §positioning.
- [ ] `docs/ARCHITECTURE.md` — layering, DI container, navigation model, error model, logging.
- [ ] `docs/SECURITY.md` — threat model, keychain strategy, pinning strategy + rotation, App Attest flow (client + prod server), what production would add.
- [ ] 30-second demo GIF of the flagship flow embedded at top of README (≤ 8 MB).
- [ ] Public TestFlight build with open invite link. Version `1.0.0`, build `≥ 1`.
  - Bundle ID: `com.ajaygirolkar.fintechvault` *(decision: personal reverse-DNS; neutral for portfolio)*
  - Team: personal Apple Developer account
  - App Store Connect: app name "FintechVault", primary category *Finance*, secondary *Developer Tools*, age rating 4+, privacy labels *Data Not Collected*.
- [ ] Test coverage report (Xcode `.xcresult` export) linked in README.
- [ ] No `print` statements; no force-unwraps in non-test code (enforced by SwiftLint dev-time).
- [ ] Runs cleanly on iPhone 15 simulator (iOS 17) and a physical iPhone with Face ID.

---

## 12. Out of scope (deliberate cuts)

| Cut | Reason |
|---|---|
| Real account aggregation (Plaid / Yodlee) | Requires real backend + vendor relationships; out of budget and off-message for a security-patterns demo. |
| Real payment rails (ACH / UPI / SEPA) | Same as above; also regulatory exposure a portfolio repo should not invite. |
| Push notifications | Unlocks no unique fintech signal vs. time cost; cut unless < 1 hr remains at end. |
| Multi-user / multi-device sync | Would force a real backend; demo is deliberately device-local. |
| Localization beyond `en` | Time sink with low signal for the target reviewer. |
| iPad-specific layout | Must not crash on iPad; adaptive layout is not designed. |
| Jailbreak detection heuristics | High false-positive risk in a demo; discussed in `docs/SECURITY.md` instead. |
| Real App Attest server verification | Stub the server, document the real flow — client-side calls remain genuine. |
| CI (GitHub Actions) | Nice-to-have; stretch goal only if < 1 hr remaining. |

---

## 13. Time budget breakdown (18 hrs)

| Phase | Hours | Scope |
|---|---:|---|
| **1. Setup & skeleton** | 1.5 | Xcode project, folder layout (Domain/Data/Presentation), SwiftLint, `os.Logger` setup, DI container, `VaultError`, Coordinator scaffolding, bundle ID + signing, empty TestFlight upload path verified. |
| **2. Security layer** | 4.0 | `KeychainService`, `BiometricAuthenticator`, `CryptoService`, `AppAttestService` (client real, server stubbed), `PinnedURLSessionDelegate`, unit tests for all of the above (hit the 70% target here). |
| **3. Dashboard + account detail** | 3.0 | Fixtures, `AccountsRepository` + mock/remote impls, account cards, Swift Charts 30-day trend with scrub, account-detail transactions list + per-day scrub, empty/loading/error states. |
| **4. Transfer flow (flagship polish)** | 4.0 | 3 sub-screens, validation, biometric re-auth, OTP mock with TTL, success animation + haptics, audit-log write, dashboard balance refresh. Full state matrix polished. |
| **5. Onboarding + Settings + Unlock polish** | 1.5 | Onboarding pages, Settings (biometric toggle, key rotation, audit log, logout), biometric unlock screen with lockout. |
| **6. Tests (flagship UI test + gap-fill unit tests)** | 1.5 | XCUITest for unlock → transfer → success; top up any coverage gaps on security layer. |
| **7. README + docs + GIF** | 1.5 | README hero, architecture Mermaid, screenshots (6–8), 30s demo GIF, `docs/ARCHITECTURE.md`, `docs/SECURITY.md`. |
| **8. TestFlight submission** | 1.0 | Archive, upload, App Store Connect metadata, export compliance, invite link, smoke-test from a fresh device. |
| **Buffer** | 0.0 | No buffer — overflows come from §12 "Out of scope" candidates (push notifs, CI, iPad) or by tightening Settings/Onboarding. |
| **Total** | **18.0** | |

**Overflow protocol:** if a phase overruns by > 25%, the next candidate cut is Settings key-rotation → simple toast instead of real rotation. After that, Account-Detail scrub → static chart. These cuts are pre-authorised so no decision is needed mid-build.

---

## 14. Open questions

1. **Apple Developer account** — do you already have a paid Apple Developer Program membership active? (Required for TestFlight; if not, the TestFlight line in §11 slips and the repo ships without a public build until enrolment completes.)
2. **Repo host** — is this repo already on GitHub under your personal account, or should the first commit create a fresh public repo named `FintechVault`?
3. **TestFlight reviewer credentials** — App Review requires a demo account for sign-in screens. Since unlock is biometric-only (no username/password), is the plan to mark the app as not requiring sign-in for review, with a note that biometrics are simulated on simulator? *(Proposed default: yes — document in App Store Connect "Sign-in required: No" with an App Review note.)*
4. **App icon & brand** — do you want a custom icon designed (adds ~1 hr, cuts from Settings polish), or use a vault/SF-Symbols-based generated icon? *(Proposed default: SF-Symbols-based generated icon, neutral dark-navy background — zero time cost, looks intentional.)*
5. **SPM modularisation** — firm go/no-go? *(Proposed default: no — folder-structured as modules, single target, preserves the architectural signal without burning 2 hrs. Only reconsider if Phase 1 finishes early.)*
