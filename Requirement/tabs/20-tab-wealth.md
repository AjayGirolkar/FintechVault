---
doc: tabs/20-tab-wealth
status: draft
owner: product
last-updated: 2026-04-20
---

# Wealth Tab

## 1. Purpose & user story

> *As Priya (wealth-tracker), I want a single screen that answers "what is my net worth, what moved today, and are my SIPs/goals on track?" — without depending on the quality of each broker's or fund house's app. As Rohan (daily-driver), I check this tab once a week to feel in control.*

Wealth is **read-only**. FinVault does not execute trades or fund transactions (see [03-security-and-compliance.md](../03-security-and-compliance.md) — SEBI note). Every "Invest" / "Top-up" CTA deep-links to the partner app (mocked) or shows a "Coming soon" sheet.

**Primary personas**: P2 (wealth tracker). P1 uses lightly.

## 2. Primary screens & navigation graph

```
WealthTab (root)
  ├── Net-worth hero
  ├── Breakdown by asset class (cards)
  │   └── Tap a class card → push(.classHoldings(assetClass))
  │                            └── Tap a holding → push(.holdingDetail(holdingID))
  ├── SIPs section → push(.sipsList)
  │                   └── Tap a SIP → push(.sipDetail(sipID))
  ├── Goals section → push(.goalsList)
  │                    └── Tap a goal → push(.goalDetail(goalID))
  │                                       └── Edit → present(.goalEditor(goalID))
  ├── Link account CTAs (NPS / EPF / Demat / MF) → present(.linkFlow(kind:))
  └── Tap "See all transactions" → switchTab(.transactions, route: .historyAll(filter: .wealth))
```

### Route enum

```swift
enum WealthRoute: Hashable {
    case root
    case classHoldings(assetClass: AssetClass)
    case holdingDetail(holdingID: UUID)
    case sipsList
    case sipDetail(sipID: UUID)
    case goalsList
    case goalDetail(goalID: UUID)
}

enum WealthSheet: Identifiable, Hashable {
    case linkFlow(kind: LinkKind)        // mocked consent flow
    case goalEditor(goalID: UUID?)        // nil = create new
    case holdingActions(holdingID: UUID)  // bottom-sheet with Invest more / Sell / Set alert
    var id: Self { self }
    enum LinkKind: Sendable, Hashable { case nps, epf, demat, mutualFund, gold, fd }
}
```

## 3. Feature list

### MVP (P0)

| # | Feature | Notes |
|---|---|---|
| W-M1 | Net-worth hero with day-change + all-time return | Swift Charts line chart (90d net worth) |
| W-M2 | Asset class breakdown cards | Stocks, MF, NPS, EPF, FDs, Gold, Cash — 7 cards; each shows value, day Δ, sparkline |
| W-M3 | Donut / stacked allocation visualisation | Swift Charts, tap segment → deep-link to class holdings |
| W-M4 | Holdings list per asset class | Sort: value desc / name / today Δ |
| W-M5 | Holding detail | Price chart (90d), P&L card, linked SIPs list, disclaimer footer |
| W-M6 | SIPs list + detail | Active / paused; pause / resume / cancel actions (biometric) |
| W-M7 | Goals list + goal detail + goal editor | Target amount + date; progress ring; linked holdings |
| W-M8 | Link account flows (mocked) | NPS (PRAN), EPF (UAN), Demat (client ID), MF (PAN), Gold, FD — each a 2-screen consent → success |
| W-M9 | SEBI-compliant disclaimer footer on every screen | "Values shown are for tracking only. FinVault does not execute trades." |
| W-M10 | Hide-amounts preference respected | Masks every `₹` on the tab |
| W-M11 | Empty state (no linked accounts) | Hero says "Track your wealth across all accounts" + CTA to link |
| W-M12 | Pull-to-refresh | Re-runs `LoadPortfolioUseCase` |
| W-M13 | "Prices may be delayed" badge on stocks | Next to price column header |

### Future / Stretch (P1–P2)

| # | Feature | Notes |
|---|---|---|
| W-S1 | Real consent-flow integrations (Digilocker, Account Aggregator) | Post-MVP |
| W-S2 | Tax section (capital gains summary, 80C utilisation, LTCG vs STCG) | Requires classification logic |
| W-S3 | Goal recommendations based on income & age | Rule-based, no ML |
| W-S4 | Price alerts per holding | Local notifications |
| W-S5 | Compare SIPs (CAGR vs benchmark) | Benchmark data fixture |
| W-S6 | XIRR / CAGR calculations per holding | Pure Swift, pure-function maths |
| W-S7 | Net-worth projection chart (goal-based) | Simple compounding model |
| W-S8 | Export portfolio CSV | Touches `DataExportUseCase` |

## 4. UX references

> Review and confirm URLs before implementation.

| # | App / Shot | What to borrow | URL |
|---|---|---|---|
| 1 | INDmoney — Dashboard | Net-worth hero layout; asset class cards; allocation donut | _(user to confirm)_ |
| 2 | Groww — Holdings list | Dense holdings table; sort chips | _(user to confirm)_ |
| 3 | Zerodha Kite — Portfolio | Price-chart panel + P&L card layout | _(user to confirm)_ |
| 4 | Dribbble — "portfolio tracker dark mode ios" | Donut allocation + gradient hero | _(user to confirm)_ |
| 5 | Dribbble — "SIP tracker ios minimalist" | SIP progress ring + installment timeline | _(user to confirm)_ |

**Pattern notes**: do **not** borrow INDmoney's aggressive cross-sell banners or Groww's buy/sell CTAs — FinVault is tracker-only. Borrow density and hierarchy, not growth-loops.

## 5. Wireframe sketches

### Wealth root

```
┌─────────────────────────────────────────────┐
│ Wealth                            ⚙ 🔔     │
├─────────────────────────────────────────────┤
│  ┌────────────────────────────────────────┐│
│  │ Net worth                          ↗ 1.8││
│  │ ₹18,42,350                             ││
│  │ Today      ₹+4,210  ↗ 0.23 %           ││
│  │ All time   ₹+2,31,120  ↗ 14.4 %         ││
│  │ ── [ 90d line chart, scrubbable ] ──   ││
│  └────────────────────────────────────────┘│
│                                             │
│  Allocation        [ donut ]                │
│  Stocks 34% · MF 28% · NPS 12% · EPF 10% ...│
│                                             │
│  ── Breakdown ──────────────────────────    │
│  ┌─────────┐  ┌─────────┐                   │
│  │ Stocks  │  │   MF    │                   │
│  │ ₹6.3L   │  │ ₹5.1L   │                   │
│  │ ↗ 1.1%  │  │ ↘ 0.3%  │                   │
│  │ ──spk── │  │ ──spk── │                   │
│  └─────────┘  └─────────┘                   │
│  ┌─────────┐  ┌─────────┐                   │
│  │  NPS    │  │  EPF    │                   │
│  │ ₹2.2L   │  │ ₹1.8L   │                   │
│  └─────────┘  └─────────┘                   │
│  ... (FDs, Gold, Cash)                      │
│                                             │
│  ── SIPs ──────────────── See all  ───────  │
│  ⚪️ PPFAS Flexi Cap  ₹5,000/mo · 18mo  ●   │
│  ⚪️ HDFC Index       ₹3,000/mo · 24mo  ●   │
│                                             │
│  ── Goals ─────────────── See all  ───────  │
│  🏠 Down payment  62 % — ₹12.4L / ₹20L     │
│  🏖 Retirement    18 % — ₹18L / ₹1Cr      │
│                                             │
│  ── Link more accounts ──────────────────   │
│  [ + NPS ] [ + EPF ] [ + Demat ] [ + MF ]   │
│                                             │
│  Disclaimer: Values shown are for tracking  │
│  only. FinVault does not execute trades.    │
└─────────────────────────────────────────────┘
```

### Class holdings (e.g. Stocks)

```
┌───────────────────────────────────────────┐
│ ‹ Stocks             Sort ▾  (By value)  │
├───────────────────────────────────────────┤
│ Current  ₹6,32,120     Day  ↗ 1.1%       │
│ Invested ₹5,40,000     All  ↗ 17.1%      │
│ ── [ class value 90d spark ] ────────    │
├───────────────────────────────────────────┤
│ RELIANCE        25 @ ₹2,864   ₹71,600    │
│                    ↗ 0.9%  ₹+640 today   │
│ TCS              18 @ ₹3,720   ₹66,960   │
│                    ↘ 0.3%  ₹-200         │
│ ...                                       │
├───────────────────────────────────────────┤
│ Prices may be delayed                     │
└───────────────────────────────────────────┘
```

### Holding detail

```
┌───────────────────────────────────────────┐
│ ‹ RELIANCE INDUSTRIES                    │
├───────────────────────────────────────────┤
│ ₹2,864    ↗ 0.9%   ₹+25 today            │
│ ── [ 90d price chart w/ scrub ] ──       │
│ 1W · 1M · 3M · 6M · 1Y                   │
├───────────────────────────────────────────┤
│ Your holding                              │
│ Quantity            25                    │
│ Avg buy price       ₹2,160                │
│ Invested            ₹54,000               │
│ Current             ₹71,600               │
│ P&L                 ↗ ₹+17,600  (+32.6%)  │
├───────────────────────────────────────────┤
│ Linked SIPs                               │
│ (none — you bought this directly)         │
├───────────────────────────────────────────┤
│ [ Invest more ] [ Set alert ]             │ ← mocked
│ Disclaimer ...                            │
└───────────────────────────────────────────┘
```

### Goal editor

```
┌───────────────────────────────────────────┐
│ ‹ New goal                      Save    │
├───────────────────────────────────────────┤
│ Icon   [ 🏠 ▾ ]                           │
│ Name   [ Down payment            ]        │
│ Target amount  [ ₹20,00,000       ]       │
│ Target date    [ Oct 2029    📅  ]        │
│ Monthly contribution [ ₹25,000    ]       │
│ Link holdings  [ Select... ]              │
└───────────────────────────────────────────┘
```

## 6. Data needs

See [04-data-model.md](../04-data-model.md). Wealth-specific summary:

### Entities consumed (new)
`PortfolioSnapshot`, `AssetClassSummary`, `Holding`, `PricePoint`, `MutualFundScheme`, `NPSAccount`, `EPFAccount`, `FixedDeposit`, `SIP`, `FinancialGoal`, `AssetClass`.

### Use cases
- `LoadPortfolioUseCasing` — snapshot + net-worth history
- `LoadHoldingsForClassUseCasing` — filtered holdings list
- `LoadHoldingDetailUseCasing` — holding + price history + linked SIPs
- `LoadSIPsUseCasing` / `PauseSIPUseCasing` / `ResumeSIPUseCasing` / `CancelSIPUseCasing`
- `LoadGoalsUseCasing` / `UpsertGoalUseCasing` / `DeleteGoalUseCasing`
- `LinkNPSAccountUseCasing` / `LinkEPFAccountUseCasing` (stretch: demat, MF)

### Repositories
`PortfolioRepository`, `HoldingsRepository`, `NPSRepository`, `EPFRepository`, `SIPsRepository`, `GoalsRepository`.

## 7. Security hooks

| Action | Biometric | Audit |
|---|---|---|
| Link NPS / EPF / Demat (mocked consent) | ✅ | `wealthAccountLinked` |
| Pause / Resume / Cancel SIP | ✅ | `sipPaused` / `sipResumed` / `sipCancelled` (add to catalog) |
| Delete goal | ✅ | `goalDeleted` (add to catalog) |
| View portfolio (read-only) | ❌ | — |
| Tap "Invest more" (mocked) | ❌ (would be ✅ in real impl) | — |

Link flows never store real PRAN / UAN; only last-4 stored; full value mocked-returned.

Hide-amounts preference masks: net-worth hero, every `AssetClassSummary.currentValue` / day Δ, every `Holding` current-value + P&L, every goal current/target amount.

## 8. Edge cases & states

| State | Cause | Behaviour |
|---|---|---|
| Empty portfolio | No linked accounts | Hero copy "Link your first account to see your wealth"; show link-account tiles prominently |
| Partial data | Some classes failed to load | Per-class error cards with "Retry" inline; other classes render |
| Loss state | `netWorthDelta < 0` | Hero + cards render in `danger` tone; chart gradient red |
| No price history | Holding has 0 price points | Chart area shows `EmptyStateView("No price data")`; P&L still calculated from avg buy & current price |
| SIP cancelled mid-month | — | Show terminal state "Cancelled on …"; no next-installment date |
| Goal target past | `targetDate < now` | Banner "Goal date has passed. Update target?" |
| Link consent refused | User cancels biometric | No state change; toast "Linking cancelled" |
| Offline | No cached snapshot | `ErrorView` with "Offline"; cached snapshot if available |
| Hide-amounts | Preference on | Replace all money with `₹••••••`; charts keep shape |

## 9. Accessibility & localisation

- Net-worth hero VoiceOver: "Net worth, eighteen lakh forty-two thousand three hundred fifty rupees, up zero point two three percent today. Tracker only."
- Asset class cards: each card is one VoiceOver unit grouping value + day change + sparkline description ("trending up over 30 days").
- Chart scrubbing announces point value via `accessibilityValue` on drag.
- Donut allocation legend doubles as tap targets — same class opens either way.
- SIP progress ring: accessibility value reads "Seventy-five percent complete, eighteen of twenty-four installments".
- Disclaimer footer: always present; has `.accessibilityAddTraits(.isStaticText)` and is announced after main content via correct ordering.

## 10. Acceptance criteria (MVP)

- [ ] Tab opens to net-worth hero with chart + day delta + all-time delta.
- [ ] Allocation donut renders with at least 4 asset classes; tapping a segment deep-links to that class's holdings.
- [ ] Breakdown cards render 7 classes (stocks, MF, NPS, EPF, FDs, gold, cash); each has value + day Δ + sparkline.
- [ ] Holdings list under a class is sorted by value desc by default; supports sort-by-name and sort-by-day-change.
- [ ] Tapping a holding opens detail with 90-day chart (scrubbable), P&L card, linked SIPs.
- [ ] SIPs section shows active SIPs; pausing a SIP requires biometric and updates the state.
- [ ] Goals section shows at least one goal; editing saves; deleting requires biometric.
- [ ] Link-account CTA opens mocked consent sheet; confirming adds to portfolio.
- [ ] Empty state shown for a fresh user with no linked accounts.
- [ ] Hide-amounts ON masks every ₹ value on the tab.
- [ ] Disclaimer footer visible on root, class, holding, SIP, goal screens.
- [ ] Dark mode + Dynamic Type (Accessibility3) both render correctly.
- [ ] VoiceOver walkthrough announces hero, allocation, breakdown cards, SIP rows, goals.
- [ ] Flagship transfer test still passes (no regression from Wealth work).

## 11. Open questions

1. NAV / price refresh cadence — on-demand via pull-to-refresh only, or also on tab enter? (Default: on tab enter if > 5 min since last; pull-to-refresh to force.)
2. Should SIP pause/resume emit its own audit event kinds, or roll into a single `sipStateChanged`? (Default: separate kinds for clarity.)
3. Goal linked-holdings — one holding can be linked to multiple goals? (Default: yes — realistic.)
4. Gold holdings — track in grams + ₹, or just ₹? (Default: grams + ₹; gold fixture includes both.)
5. Show cash-and-bank as an asset class card, or blend with Accounts tab only? (Default: show it; otherwise net-worth doesn't add up visually.)
