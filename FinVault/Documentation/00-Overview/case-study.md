# FintechVault — Case Study

*How a senior iOS engineer architects a regulated-fintech app — and ships it with an AI-agent workflow.*

---

## The problem

Fintech hiring managers and founders can't tell, from a résumé, whether an iOS engineer has actually
shipped **regulated** software — apps where a security review, not a designer, is the gate. Most
portfolio apps demo a pretty UI over a toy backend; the security story is a README claim.

**Goal:** a repo a reviewer can audit in 60 seconds and conclude *"this person has shipped regulated
apps before"* — where every security claim links to real, exercised code.

## Constraints (deliberate)

- **~18 hours, side-hustle pace.** Depth over breadth: one flagship flow at App-Store quality; every
  other screen compiles, navigates, and looks intentional.
- **No real money, PII, or backend** — but the network/crypto/attestation layers are *real* so they're
  auditable, not stubbed.
- **Apple frameworks only** in the app target. iOS 17+, Swift 5.9+, SwiftUI-first.

## Architecture decisions

**MVVM + Coordinator + Clean layering.** Views bind to `@Observable @MainActor` view models;
coordinators own navigation and build dependencies. Every cross-layer boundary
(View → ViewModel → Use Case → Repository) is a `protocol`, so business logic is unit-tested against
in-memory stubs with zero network. That single decision is what makes the test suite fast and
deterministic — and what lets the data layer swap from JSON fixtures to Supabase without touching a
view model.

**Typed errors.** One `VaultError` model end-to-end. No stringly-typed failures, no silent `try?`.
Each layer maps foreign errors (e.g. SecurityKit) into the domain model at its boundary.

**Shared primitives as a Swift package.** Keychain, CryptoKit, App Attest and certificate pinning
live in [iOSKit](https://github.com/AjayGirolkar/iOSKit) — a multi-module SPM package (SecurityKit,
NetworkingKit, ThemeKit, …). The app consumes them via protocols, so the security layer is reusable
across projects and testable in isolation.

## The security story (the part reviewers actually check)

| Concern | What's real |
|---|---|
| Biometric unlock | `LocalAuthentication`, passcode fallback, 3-strike lockout + audit entry |
| Encrypted storage | Keychain with access-control flags (SecurityKit) |
| Crypto | CryptoKit symmetric primitives |
| Device attestation | DCAppAttest key generation + assertion (verifier stubbed for demo) |
| Transport | Certificate-pinned `URLSession` |
| Leakage | Scene-phase blur overlay; reveal-PAN behind biometric |

The security layer carries the highest test coverage in the repo — the claim and the proof ship
together.

## Design system

The visual layer is governed by an **Apple-restraint** token system (`FinColors`, `FinTypography`,
`FinSpacing`/`FinRadius`) and a component set (`FinCard`, `FinAmountText`, `FinDeltaPill`,
`FinEmptyState`, buttons, `finScrollReveal`). One accent, muted gain/loss semantics, motion gated on
Reduce Motion. The rule *"no raw colors or fonts in `Features/`"* is enforced as a review gate and
encoded as a reusable Claude skill, so consistency survives across a large screen count rather than
drifting per feature.

## AI as a force multiplier

The app was built with a **senior-iOS-plus-AI-agent** workflow: tightly-scoped sessions, a per-session
TODO hand-off to preserve context, project conventions captured as skills so they aren't re-derived,
and a token-discipline budget tracked per task. The engineer stays the architect; the agent removes
the typing and the boilerplate. This case study, the README, and the test suite were produced inside
that loop.

## Outcome

- A flagship transfer flow that feels shipped: haptics, empty/loading/error states, Dynamic Type,
  VoiceOver, light + dark.
- A security layer that's auditable, not asserted — with direct file links from the README.
- A clean, protocol-injected architecture that's already mid-migration to a real Supabase backend
  without view-model churn — evidence the layering holds under change.

> Reference/portfolio project. No real money, accounts, or PII.
