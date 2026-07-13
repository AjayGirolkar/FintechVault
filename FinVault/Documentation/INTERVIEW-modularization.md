---
title: Modularization & Build-Time Scaling — Architect Tier
companion: INTERVIEW-PREP-iOS-Architecture.md
status: active
last-updated: 2026-06-21
---

# Modularization — SPM packages, build graph, module boundaries

> Architect-vs-senior signal. A senior writes clean layers in one target; an architect splits the app into a **dependency graph** that scales build time, ownership, and testability across a team. FinVault is mid-migration: `iOSKit` is already a **remote SPM package** (re-exports `AIKit` + `SharedUtils`); the app target is still a monolith. That tension *is* the interview answer.

## 1. Why modularize (lead with the forces, not "clean code")

| Force | Monolith pain | Module win |
|-------|---------------|-----------|
| **Build time** | one-char edit recompiles the whole app | only the touched module + dependents rebuild; unchanged modules are cached |
| **Ownership** | every team edits one target → merge churn | a team owns a package; PRs scoped |
| **Boundary enforcement** | `import Data` from a View compiles fine | cross-module access is a **compile error**, not a lint warning |
| **Testability** | test target links everything, slow | test a package in isolation, fast |
| **Reuse** | copy-paste across apps | `iOSKit` shipped to N apps via SPM |

The honest opener: *"Modularization is a build-time + org-scale lever, not an aesthetic. I split when build time or merge churn becomes measurable; until then a layered monolith with lint-enforced boundaries is cheaper."*

## 2. The FinVault package graph (proposed target state)

```mermaid
flowchart TD
    APP[FinVault app target<br/>Features + AppContainer] --> DS[FinVaultDesignSystem]
    APP --> DOM[FinVaultDomain]
    APP --> NET[FinVaultNetworking]
    APP --> SEC[FinVaultSecurity]
    NET --> DOM
    SEC --> DOM
    DS --> DOM
    DOM --> KIT[iOSKit remote pkg<br/>AIKit + SharedUtils]
    NET --> KIT
```

**The rule that makes it work:** arrows point toward `Domain`. `Domain` depends on nothing app-specific (mirrors Clean Architecture's dependency rule, now compiler-enforced). A View in the app target **cannot** `import FinVaultNetworking` if it isn't a declared dependency — the boundary is structural.

| Package | Contents | Why its own module |
|---------|----------|--------------------|
| `FinVaultDomain` | entities (`Money`, `Account`), repo **protocols**, use cases, `VaultError` | pure Swift, zero UIKit/net — the reuse + test core |
| `FinVaultDesignSystem` | `FinColors`/`FinTypography`/`FinSpacing`, `FinCard`, components | designers/UI team own it; enforces "no raw colors in Features" at link time |
| `FinVaultNetworking` | `SupabaseREST` actor, DTOs, `NetworkError` | swap transport without touching Domain |
| `FinVaultSecurity` | Keychain, CryptoKit, biometric, pinning, App Attest | highest-scrutiny code, isolated review surface |
| `iOSKit` (remote) | `AIKit`, `SharedUtils` re-export | already shipped cross-app |

## 3. Enforcing the boundary (the part juniors miss)

Two ways to make "Features must not import Data" a **build error**:

1. **SPM module boundaries (strong)** — if `Features` lives in the app target and `Networking` is a separate package, `import FinVaultNetworking` only works where declared as a dependency. Wrong layer → won't compile. This is ROADMAP P1 #7/#8.
2. **SwiftLint custom rule (interim, in-monolith)** — until the split lands, a lint rule bans `import` of `Data/*` from `Features/*`. Cheap, catches drift, but it's a *warning gate*, not structural.

```yaml
# .swiftlint.yml — interim boundary guard before the package split
custom_rules:
  no_data_import_in_features:
    included: "FinVault/Features/.*"
    regex: "import\\s+(Data|Networking)\\b"
    message: "Features must depend on Domain protocols, not Data impls."
    severity: error
```

> **Gotcha:** lint runs on changed files in CI; a force-push or skipped hook bypasses it. SPM boundaries can't be bypassed — that's why an architect treats lint rules as a *migration crutch*, not the destination.

## 4. Internal SDK API design (what you expose)

When a layer becomes a package, its `public` surface becomes an API contract:

- **`public` is a promise.** Default everything `internal`; mark `public` deliberately. A leaked `public` type is a future breaking change.
- **`@_spi(...)`** for "public across my packages but not the public SDK" — keeps test/internal hooks out of the consumer API.
- **Protocol-first public surface** — expose `any AccountsRepositorying`, hide the concrete `LiveAccountsRepository`. Consumers bind to the protocol; you refactor the impl freely.
- **Resource bundles** — a design-system package ships assets via `.process("Resources")` and `Bundle.module`; the app can't reach in for a raw asset path.
- **Semantic versioning** — tag the package; consumers pin (`from: "1.2.0"`). FinVault already pins `iOSKit` — call out that **editing local `iOSKit/` doesn't affect the build** because it's a pinned remote dep (a real gotcha you hit).

## 5. Build-time levers an architect names

- **Incremental compilation** — modules cache; the win scales with how *acyclic* the graph is. A cycle (or a god-module everyone imports) kills it.
- **`-warnings-as-errors` per module** — quality gate scoped, not global.
- **Explicit module dependencies** + `ENABLE_MODULE_VERIFIER` — catch non-modular headers early.
- **Measure before splitting** — `xcodebuild -showBuildTimingSummary`, or the build-timing trace. *Split the module that's on the critical path, not the one that's easy.*
- **Avoid the "everything imports DesignSystem" funnel** — a token change shouldn't recompile the app. Keep tokens tiny + stable; volatile components in a sub-module.

## Rapid-fire Q&A

- **Q: When do you modularize?** When build time or merge churn is measured-painful. Not before — a premature package graph adds version-pinning + cross-module ceremony for no payoff.
- **Q: How do you stop a View importing the network layer?** Make it a separate SPM package so it's a compile error; lint rule is the interim guard.
- **Q: What goes in the lowest module?** `Domain` — pure entities + protocols, depended on by all, depending on (almost) nothing. Reuse + test core.
- **Q: Downside of modularization?** Version pinning friction (FinVault's `iOSKit` local-edit gotcha), cross-module `public` surface to maintain, more project config. Pay it only when the build/team forces it.
- **Q: Cyclic dependency between two modules?** Extract the shared types into a third lower module both depend on; or invert with a protocol owned by the lower one. Never `@testable import` to dodge it.
- **Q: How do you ship a module to other apps?** SPM package, semver tag, protocol-first `public` API, `Bundle.module` for resources — exactly the `iOSKit` model.

**What the interviewer tests:** do you treat modularization as a measured build/org lever with real trade-offs, and can you enforce boundaries *structurally* (SPM) vs *aspirationally* (lint).
