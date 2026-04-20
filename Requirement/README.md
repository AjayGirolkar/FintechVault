# FinVault — Requirement Documents

> Multi-tab India-first fintech super-app spec. Each tab is documented in its own file so you can edit, re-scope, or ship them independently.

## How to use these docs

1. Start with [00-product-overview.md](00-product-overview.md) for the "why".
2. Read [01-architecture-delta.md](01-architecture-delta.md) to understand how the current FinVault app changes structurally.
3. Dive into any tab under [`tabs/`](tabs/) — each is self-contained and follows the same template.
4. Use [99-roadmap.md](99-roadmap.md) to decide which tab to build next.

**Rule**: never duplicate content across docs. If a concept is cross-cutting (e.g. security, design tokens, audit events), it lives in one of the shared docs (`02`, `03`, `04`, `05`) and tab docs link to it.

## Document map

### Shared / cross-cutting

| # | Doc | Purpose |
|---|-----|---------|
| 00 | [Product Overview](00-product-overview.md) | Vision, personas, success metrics, India glossary, out-of-scope |
| 01 | [Architecture Delta](01-architecture-delta.md) | How the existing MVVM+Coordinator architecture extends to multi-tab |
| 02 | [UX & Design System](02-ux-design-system.md) | Tokens, components, haptics, Dribbble reference strategy |
| 03 | [Security & Compliance](03-security-and-compliance.md) | Biometric re-auth matrix, audit events, compliance advisory |
| 04 | [Data Model](04-data-model.md) | All new domain entities + repository protocols |
| 05 | [Testing Strategy](05-testing-strategy.md) | Unit + UI test matrix, fixtures, launch-arg fakes |

### Per-tab

| Tab | Doc | Purpose |
|-----|-----|---------|
| Home | [10-tab-home.md](tabs/10-tab-home.md) | Greeting, net-worth hero, quick actions, offers, notifications |
| Wealth | [20-tab-wealth.md](tabs/20-tab-wealth.md) | INDmoney-style portfolio: stocks, MF, NPS, EPF, FDs, gold, SIPs, goals |
| Transactions | [30-tab-transactions.md](tabs/30-tab-transactions.md) | QR pay, UPI, bills, recharge, travel, flagship transfer, unified history |
| Accounts | [40-tab-accounts.md](tabs/40-tab-accounts.md) | Bank accounts, credit cards, bill management, statements |
| Profile | [50-tab-profile.md](tabs/50-tab-profile.md) | Personal details, KYC, addresses, beneficiaries, settings, logout |

### Execution

| # | Doc | Purpose |
|---|-----|---------|
| 99 | [Roadmap](99-roadmap.md) | Phased implementation order, dependencies, per-phase deliverables |

## Per-tab template (applied to every `tabs/*.md`)

1. Purpose & user story
2. Primary screens & navigation graph
3. Feature list — MVP (P0) + Future/Stretch (P1/P2)
4. UX references (Dribbble / Behance / app shots)
5. Wireframe sketches (ASCII)
6. Data needs (entities, repositories, use cases — links to `04-data-model.md`)
7. Security hooks (links to `03-security-and-compliance.md`)
8. Edge cases & states
9. Accessibility & localisation
10. Acceptance criteria (MVP checklist)
11. Open questions

## Locked decisions (session 2026-04-20)

| Decision | Choice |
|---|---|
| Market | India-first (UPI, NPS, EPF, IRCTC, DISCOMs) |
| Tabs | 5: Home / Wealth / Transactions / Accounts / Profile |
| UX source | Curated Dribbble / Behance / public-app references (user reviews URLs) |
| Scope | MVP + Future/Stretch per tab |
| Backend | All mocks, protocol-ready for real API swap |
| Hardware | Real AVFoundation QR + biometric; OCR mocked |
| Flagship transfer | Moves entirely under Transactions tab |

## Conventions

- All Swift code references follow the [finvault-conventions skill](../.claude/skills/finvault-conventions/SKILL.md). Don't re-derive; invoke the skill when writing code.
- Root source of truth for the original app is [REQUIREMENTS.md](../REQUIREMENTS.md). These documents **extend** it; they do not replace it.
- Status of each doc is tracked in its own front-matter (`status: draft | in-review | approved | implemented`).
