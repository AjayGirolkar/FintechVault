# FintechVault

> A reference iOS app demonstrating **regulated-fintech patterns** on iOS 17+: biometric unlock,
> encrypted local storage, device attestation, certificate-pinned networking, and an MFA-gated
> fund-transfer flow — every security-sensitive path genuinely wired (LocalAuthentication, Keychain,
> App Attest, CryptoKit, pinned URLSession), not stubbed.

<!-- Hero screenshot — drop marketing/hero.png here after S-UI-4 capture -->
<!-- ![FintechVault](marketing/hero.png) -->

**SwiftUI-first · MVVM + Coordinator · Clean Architecture · protocol-injected · fully testable.**
Built by a senior iOS engineer (11+ yrs, banking/fintech — HSBC, TIAA). No real money, no real PII.

---

## Why this repo exists

It's a portfolio piece for fintech founders, neobank CTOs, and wealth/trading hiring managers.
The **60-second test**: read this README, watch the demo, and conclude *"this person has shipped
regulated apps before."* Security claims below link straight to the implementing code.

## Demo

<!-- 20–30s demo GIF — drop marketing/demo.gif here after S-UI-4 capture -->
<!-- ![Demo](marketing/demo.gif) -->

**Flagship flow:** Launch → App Attest gate → biometric unlock → dashboard → **Transfer**
(source/destination → amount + memo → review + biometric re-auth + 6-digit OTP) → success
(haptic + spring) → balances + audit log update. Every screen on this path is pixel-complete
with empty/loading/error states, Dynamic Type, VoiceOver, and light + dark mode.

## Features

- **Biometric vault** — Face ID / Touch ID unlock, passcode fallback, 3-strike lockout + audit entry.
- **MFA fund transfer** — multi-step, validated (≤ balance, no same-account), biometric re-auth + OTP.
- **Wealth** — net-worth hero (animated count-up), allocation donut, holdings, SIPs, goals, AI analysis.
- **Accounts & cards** — Swift Charts balance trends, reveal-PAN behind biometric.
- **Security posture** — App Attest gate, cert-pinned networking, screenshot/scene-phase blur.
- **Polish** — signature motion (scroll reveal, hero count-up), success haptics, designed empty states.

## Architecture

```
┌──────────────────────────────────────────────────┐
│  SwiftUI Views        Features/*                   │  declarative, dumb
├──────────────────────────────────────────────────┤
│  ViewModels           @Observable @MainActor       │  state + intent
├──────────────────────────────────────────────────┤
│  Coordinators         navigation + DI wiring       │
├──────────────────────────────────────────────────┤
│  Use Cases            Domain/ — protocol-injected  │  business rules
├──────────────────────────────────────────────────┤
│  Repositories         Data/ — protocol-injected    │
│    ├─ Mock / JSON fixtures        (current)         │
│    └─ Supabase (Postgres/Auth)    (in progress)     │
├──────────────────────────────────────────────────┤
│  iOSKit (SPM)   SecurityKit · NetworkingKit · …    │  Keychain, CryptoKit,
└──────────────────────────────────────────────────┘  App Attest, cert pinning
```

- **MVVM + Coordinator**: views bind to `@Observable` view models; coordinators own navigation and
  build dependencies, so views and view models never construct their own services.
- **Clean layering**: Views → ViewModels → Use Cases → Repositories. Every cross-layer boundary is a
  `protocol`, so use cases and view models are unit-tested against in-memory stubs (no network).
- **Typed errors**: a single `VaultError` model — no stringly-typed failures, no silent `try?`.
- **Shared primitives** live in [iOSKit](https://github.com/AjayGirolkar/iOSKit), a multi-module
  Swift package (SecurityKit, NetworkingKit, ThemeKit, …) consumed via SPM.

## Security — verifiable, not claimed

| Concern | Implementation |
|---|---|
| Biometric unlock + fallback | [VaultBiometricAuthenticator.swift](FinVault/FinVault/Data/Security/VaultBiometricAuthenticator.swift) over `LocalAuthentication` |
| Encrypted storage (Keychain ACL) | [SecurityKit/KeychainService](https://github.com/AjayGirolkar/iOSKit/blob/main/Sources/SecurityKit/KeychainService.swift) |
| Symmetric crypto | [SecurityKit/CryptoService](https://github.com/AjayGirolkar/iOSKit/blob/main/Sources/SecurityKit/CryptoService.swift) (CryptoKit) |
| Device attestation | [SecurityKit/AppAttestService](https://github.com/AjayGirolkar/iOSKit/blob/main/Sources/SecurityKit/AppAttestService.swift) (DCAppAttest, stubbed verifier in demo) |
| Certificate pinning | [NetworkingKit/CertificatePinningValidator](https://github.com/AjayGirolkar/iOSKit/blob/main/Sources/NetworkingKit/CertificatePinningValidator.swift) |
| Error mapping | [SecurityKitError+VaultError.swift](FinVault/FinVault/Data/Security/SecurityKitError+VaultError.swift) |

Security-layer tests live in [FinVaultTests/Security/](FinVault/FinVaultTests/Security/).

## Testing

Deterministic, no-network unit tests using protocol stubs / preview fixtures
([Swift Testing](https://developer.apple.com/documentation/testing)):

- **Security**: Keychain, CryptoService, certificate-pinning validator.
- **Domain**: `Money` value type.
- **ViewModels**: [Home / Wealth / Transfer](FinVault/FinVaultTests/Features/) — load/empty/error
  states, navigation routing, and transfer-request validation (amount, same-account, memo length).

```bash
xcodebuild test -scheme FinVault \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

## Design system

Apple-grade restraint — one accent, muted semantics, tasteful motion — enforced by a token layer in
[FinVault/FinVault/DesignSystem/](FinVault/FinVault/DesignSystem/): `FinColors`, `FinTypography`,
`FinSpacing`/`FinRadius`, and components (`FinCard`, `FinAmountText`, `FinDeltaPill`, `FinEmptyState`,
buttons) plus motion modifiers (`finScrollReveal`, `finCardElevation`). The system is documented as a
reusable Claude skill (`.claude/skills/finvault-design-system/`) so UI work stays consistent.

## Tech stack

iOS 17+ · Swift 5.9+ · SwiftUI (UIKit only where needed) · `@Observable` · async/await · Swift Charts
· Swift Testing · SPM ([iOSKit](https://github.com/AjayGirolkar/iOSKit)) · no third-party runtime deps
in the app target.

## Run locally

```bash
git clone https://github.com/AjayGirolkar/FintechVault.git
cd FintechVault/FinVault
open FinVault.xcodeproj   # Xcode 15+, resolves the iOSKit SPM dependency
# Scheme: FinVault · Destination: iPhone 17 Pro (or any iOS 17+ sim) · ⌘R
```

The app runs entirely on **bundled JSON fixtures** — no backend or credentials required. (A Supabase
backend, Mumbai region, is being wired in parallel; see [BACKEND_TODO.md](BACKEND_TODO.md).)

## Demo personas

Five seeded personas exercise distinct UX states (rich → entry-state → retiree → spender):

| Persona | Profile | Why it exists |
|---|---|---|
| **Ajay Girolkar** | Senior iOS eng — 3 accounts ₹6.5L, SIP, goals, AI analysis, 300+ txns | the rich, "everything on" state |
| **Shalini Bajpai** | Small-business owner — ₹18L+, GST mandates, business cards | dense/multi-account state |
| **Ashish Girolkar** | Student — ₹35K, no investments, sparse history | entry-state / empty UX |
| **Bhumesh Parate** | Retired investor — ₹1.2Cr+ MF/gold/EPF, dividends | wealth-heavy, no SIPs |
| **Swapnil Thawkar** | Marketing manager — heavy spender, mandates, EMIs | cards + recurring-debit state |

## Project docs

- [REQUIREMENTS.md](REQUIREMENTS.md) — source of truth (product, screens, security model, scope).
- [BACKEND_TODO.md](BACKEND_TODO.md) — Supabase migration plan + seeded data.
- [UI_TODO.md](UI_TODO.md) — UI/UX polish + showcase checklist.

---

*Reference/portfolio project. No real money, accounts, or PII. Built with a senior-iOS workflow
accelerated by AI agents.*
