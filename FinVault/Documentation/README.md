---
status: stable
last-updated: 2026-05-01
covers: 90c68dc
---

# FinVault — Architect-grade Documentation

Reference-grade documentation of FinVault's iOS architecture. Every doc is anchored to real code paths in this repo and links back to the file + line range it explains. Production gaps are hoisted into a single [`ROADMAP.md`](./ROADMAP.md).

> **Audience.** A senior iOS engineer or hiring manager who wants to understand how FinVault implements regulated-app patterns end-to-end without reading 270 source files. Each topic page answers: *what is this concept, why does it exist in FinVault, where is it in the code, how to use it well, and what's still missing for production?*

## How to read

1. **First time?** Start with [`00-Overview/01-project-overview.md`](./00-Overview/01-project-overview.md) and [`02-folder-structure.md`](./00-Overview/02-folder-structure.md).
2. **Architecture deep-dive** → [`01-Architecture/`](./01-Architecture/) — Clean Architecture, MVVM+Coordinator, DI, navigation.
3. **Language & runtime** → `02-Swift-Language/`, `03-Concurrency/`, `04-SwiftUI/` (Session 3).
4. **Domain & data layer** → `05-Domain-Layer/`, `06-Data-Layer/` (Session 4).
5. **Security & networking** → `07-Security/`, `08-Networking/` (Session 5).
6. **Testing, observability, features** → `09-Testing/`, `10-Observability/`, `11-Features/` (Session 6).
7. **Production gaps** → [`ROADMAP.md`](./ROADMAP.md).

Status of every doc lives in [`PROGRESS.md`](./PROGRESS.md). Resume context for the next writing session lives in [`HANDOFF.md`](./HANDOFF.md).

## Interview prep

> **Start here for interviews:** [`INTERVIEW-QA-GUIDE.md`](./INTERVIEW-QA-GUIDE.md) — the only Q&A-format doc. Coverage matrix over every topic + links into the deep dives below and the real code. The `INTERVIEW-*.md` files are long-form deep dives feeding it.

## Doc map

| # | Section | Purpose | Status |
|---|---|---|---|
| 00 | [Overview](./00-Overview/) | Project scope, folder layout | Session 2 ✅ |
| 01 | [Architecture](./01-Architecture/) | Clean Architecture, MVVM+Coordinator, DI, Navigation | Session 2 ✅ |
| 02 | Swift Language | Essentials + typed errors | Session 3 ⏳ |
| 03 | Concurrency | async/await, MainActor, actors, cancellation | Session 3 ⏳ |
| 04 | SwiftUI | `@Observable`, NavigationStack, Environment, design system | Session 3 ⏳ |
| 05 | Domain Layer | Entities, repository protocols, use cases | Session 4 ⏳ |
| 06 | Data Layer | Mock repositories, live repositories, SecureStoreActor, fixtures | Session 4 + 7 ⏳ |
| 07 | Security | Keychain, biometrics, App Attest, CryptoKit, pinning, audit log | Session 5 ⏳ |
| 08 | Networking | Pinned URLSession, retry policy, API client + endpoint DSL | Session 5 + 7 ⏳ |
| 09 | Testing | Current suites, strategy | Session 6 ⏳ |
| 10 | Observability | OSLog subsystems | Session 6 ⏳ |
| 11 | Features | Auth, Payment, Tabs, Transfer, others | Session 6 ⏳ |
|   | [ROADMAP](./ROADMAP.md) | P0/P1/P2 production gaps | Updated each session |

## Conventions used in these docs

- Every doc opens with YAML frontmatter (`status`, `last-updated`, `covers`).
- Code references use markdown links with line ranges: `[FinVaultApp.swift:15-23](../FinVault/FinVault/App/FinVaultApp.swift#L15-L23)`.
- Each doc ends with a `## TODO (production gaps)` section that mirrors entries in `ROADMAP.md`.
- New features are added via a `## Change log` section per doc — never rewrite, always append.
- Existing requirement specs in [`Requirement/`](../../Requirement/) are referenced, not restated.

## Source-of-truth pointers

- Conventions: [`.claude/skills/finvault-conventions/SKILL.md`](../../.claude/skills/finvault-conventions/SKILL.md)
- Architecture delta spec: [`Requirement/01-architecture-delta.md`](../../Requirement/01-architecture-delta.md)
- Security & compliance: [`Requirement/03-security-and-compliance.md`](../../Requirement/03-security-and-compliance.md)
- Data model: [`Requirement/04-data-model.md`](../../Requirement/04-data-model.md)
- Testing strategy: [`Requirement/05-testing-strategy.md`](../../Requirement/05-testing-strategy.md)
