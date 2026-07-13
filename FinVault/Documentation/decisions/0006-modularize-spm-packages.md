# ADR-0006: Modularize the app into SPM packages

- **Status:** Accepted — implementation staged (incremental, build-verified per step)
- **Date:** 2026-06-21
- **Deciders:** Ajay Girolkar

## Context
The app is a single target; `iOSKit` is already a remote SPM package. As features and team grow, a monolith target means full recompiles, merge churn, and only aspirational (lint) layer boundaries (ROADMAP P1 #7/#8).

## Decision
Extract local SPM packages incrementally, lowest layer first: `FinVaultDomain` (pure entities + protocols + use cases) → `FinVaultDesignSystem` → `FinVaultNetworking` → `FinVaultSecurity`. The app target depends on them; cross-layer misuse becomes a compile error, not a lint warning.

## Why staged, not one-shot
A package split moves files, adds `Package.swift`, rewires the xcodeproj, and forces access-level changes across hundreds of references — it requires many build-verified steps. Doing it blind would break the build. Each package is its own PR with a green build.

## Alternatives considered
| Option | Pros | Cons | Why not |
|--------|------|------|---------|
| Stay monolith + lint rules | no migration cost | boundaries bypassable; full recompiles | doesn't scale with team/build |
| Big-bang split | done at once | guaranteed long red-build period; risky review | unsafe |

## Consequences
- Positive: structural boundaries, faster incremental builds, scoped ownership (CODEOWNERS per package), reusable `Domain`.
- Negative: version-pinning friction (cf. the iOSKit local-edit gotcha), `public` API surface to maintain.
- Commits us to: extracting `FinVaultDomain` first (zero deps), one package per PR, build green at each step.
