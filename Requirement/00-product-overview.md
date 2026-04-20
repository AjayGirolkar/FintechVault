---
doc: 00-product-overview
status: draft
owner: product
last-updated: 2026-04-20
---

# 00 — Product Overview

## Vision

**FinVault is a regulated-grade India fintech super-app built in SwiftUI.** It combines the daily-driver flows of Paytm / GPay / PhonePe (scan-and-pay, bills, recharge, travel) with the wealth-tracker depth of INDmoney (stocks, mutual funds, NPS, EPF, goals), all on top of a hardened security core (biometric unlock, Keychain ACL, AES-GCM, SPKI pinning, App Attest, tamper-evident audit log).

The product keeps FinVault's original positioning — *"the code reads like someone who has shipped regulated apps before"* — but expands the surface from a single flagship transfer flow to a five-tab super-app. The flagship flow does not get weaker; it moves under the Transactions tab and becomes one of many payment paths, each built with the same polish.

## Why this evolution

The original FinVault (see [REQUIREMENTS.md](../REQUIREMENTS.md)) was scoped as an 18-hour portfolio demo: one polished flow + hard security. That is enough to prove security expertise. It is **not** enough to demonstrate:

- **Breadth** — multi-feature app organisation, coordinator composition across tabs, dependency management at scale.
- **Product sense** — India fintech-specific workflows (UPI, bill categorisation, KYC gating, autopay).
- **Data density** — dashboards with real signal (portfolio, SIPs, goals, net-worth breakdown) using Swift Charts under real-world complexity.
- **Hardware integration** — AVFoundation QR scanner, document-scan OCR (mocked), notifications.

This evolution demonstrates all of the above without abandoning the original security story.

## Personas

### P1 — Retail daily-driver ("Rohan", 28, Bengaluru SDE)
Uses UPI 10+ times a day. Wants to scan, pay, split, recharge, pay rent, pay credit card. Values speed (<2 taps to scanner). Occasionally checks investments.

### P2 — Wealth tracker ("Priya", 36, Mumbai founder)
Has accounts across 3 banks, 2 demat accounts, EPF, NPS, 4 mutual funds, some gold, a couple of FDs. Wants a single screen that answers *"what is my net worth?"* and *"how are my SIPs doing?"*. Payments secondary.

### P3 — Security-minded power user ("Arjun", 42, compliance lead)
Reviews audit log, expects biometric every foreground, tap-to-reveal amounts, masked card PAN. Cares that the app's security claims are visibly enforced in the UI (padlocks, recent-event surfaces, visible lockout states).

Each tab identifies which personas it primarily serves in its own doc's "Purpose & user story" section.

## Success metrics (demo/portfolio context — not product KPIs)

| Metric | Target | Why |
|---|---|---|
| First meaningful screen after unlock | < 600ms | Speed signals quality |
| Flagship transfer flow | Still 100% polished (haptics, states, VoiceOver) | Original S5 criterion |
| Tab switch latency | < 50ms (instant) | Confidence in structure |
| Zero `print`, zero force-unwraps, typed errors | Maintained | Original S4 criterion |
| Security layer coverage | ≥ 70% (unchanged) | Original S4 criterion |
| New use-case coverage | ≥ 50% | New floor for new surface |
| XCUITest: unlock → tab → quick-action → return | Green | Proves integration |

## 60-second elevator pitch for a reviewer

> *"FinVault is a SwiftUI iOS 17+ fintech app that demonstrates both regulated-app rigour and super-app breadth. Five tabs: a PhonePe-style home with scan-and-pay, an INDmoney-style wealth dashboard, a Paytm-style transactions hub (QR, UPI, bills, recharge, travel, flagship bank transfer), a CRED-style accounts tab for cards and autopay, and a profile tab with KYC and audit-grade settings. Everything sits on a security core with Keychain ACL, AES-GCM at rest, biometric re-auth on every payment, App Attest on cold launch, and SPKI cert pinning. Code is protocol-DI, zero singletons, 70%+ coverage on security, Swift Concurrency throughout. Built by someone who has shipped banking apps at HSBC and TIAA."*

## Out of scope (across the whole super-app)

From the original REQUIREMENTS.md, these remain out of scope:

- Real backend / payment rails
- Real App Attest server verification (client keys real, server stubbed)
- Push notifications (local notifications for reminders are in; APNs is not)
- Multi-user sync
- Localisation beyond English
- iPad layout optimisations (should render, not optimised)
- CI setup

New additions to out-of-scope for the super-app evolution:

- **Real KYC verification** (PAN/Aadhaar/Digilocker consent is mocked UX only; no real NPCI/UIDAI integration)
- **Real brokerage or mutual-fund transactions** (buy/sell CTAs open mocked success screens or stub deep-link)
- **Real IRCTC / OTA bookings** (search + review + mocked confirmation; no real PNR issuance)
- **Chat support** (button present, opens mocked ticket form only)
- **UPI PIN management** (PIN entry UX present, no NPCI integration)
- **Regulatory filings / audit exports** (audit log viewable in-app; no export to PDF/CSV in MVP — stretch goal)

## India glossary (used throughout docs)

| Term | Meaning |
|---|---|
| **UPI** | Unified Payments Interface — NPCI's real-time account-to-account rail |
| **VPA** | Virtual Payment Address — UPI handle (e.g. `rohan@okhdfcbank`) |
| **NPCI** | National Payments Corporation of India — operator of UPI, RuPay, BBPS |
| **BBPS** | Bharat Bill Payment System — unified biller system across categories |
| **DISCOM** | Distribution Company — state electricity utilities (BESCOM, MSEDCL, etc.) |
| **IMPS** | Immediate Payment Service — 24×7 interbank funds transfer |
| **NEFT** | National Electronic Funds Transfer — batch interbank transfer |
| **RTGS** | Real Time Gross Settlement — high-value real-time transfer |
| **NPS** | National Pension System — voluntary retirement savings (PRAN account) |
| **PRAN** | Permanent Retirement Account Number — NPS account identifier |
| **EPF / EPFO** | Employees' Provident Fund (Organisation) — mandatory retirement savings |
| **UAN** | Universal Account Number — EPF member identifier |
| **PAN** | Permanent Account Number — tax identifier (masked in UI except last 4) |
| **Aadhaar** | 12-digit unique ID — masked in UI except last 4 |
| **KYC** | Know Your Customer — identity verification status (Full / Min / Pending) |
| **Demat** | Dematerialised securities account (holdings in electronic form) |
| **SIP** | Systematic Investment Plan — recurring mutual-fund investment |
| **FD** | Fixed Deposit |
| **IRCTC** | Indian Railway Catering and Tourism Corporation — rail booking |
| **OTA** | Online Travel Agency (flights) |
| **PNR** | Passenger Name Record — booking reference |
| **SEBI** | Securities and Exchange Board of India — markets regulator |
| **RBI** | Reserve Bank of India — banking regulator |
| **AutoPay / eMandate** | Recurring debit authorisation under NPCI's UPI AutoPay |

## Brand & naming

- **Product name**: FinVault (unchanged — see open question below).
- **Tone**: quiet, precise, banking-grade. No emoji in UI copy. No exclamation marks.
- **Accent colour**: existing brand blue (see [02-ux-design-system.md](02-ux-design-system.md)).
- **Amounts**: Indian numbering system (`₹1,23,456.78`), not Western grouping.

## Open questions

1. Keep product name *FinVault* or rebrand for the super-app pivot? (Default: keep.)
2. Include USD display alongside ₹ for the Wealth tab? (Default: ₹-only MVP; USD as stretch.)
3. Should biometric every foreground still hold after a user has switched tabs inside a session, or only after backgrounding? (Default: only after true backgrounding > 30s; same as today.)
4. Include any regional-language support hooks now for future Hindi / Kannada / Tamil? (Default: structure strings for localisation but ship en only.)
