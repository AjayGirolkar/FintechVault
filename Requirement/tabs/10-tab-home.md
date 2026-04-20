---
doc: tabs/10-tab-home
status: draft
owner: product
last-updated: 2026-04-20
---

# Home Tab

## 1. Purpose & user story

> *As Rohan (daily-driver), I open the app and within two taps I can scan a QR, pay a contact, or see my net worth at a glance. As Priya (wealth-tracker), the Home tab tells me my net worth is up/down today and my upcoming bills won't surprise me.*

Home is the **"so, what's going on with my money today"** tab. It's a dashboard, not a destination — every widget funnels the user into a deeper tab (Wealth, Transactions, Accounts). It is not a feed and does not try to be.

**Primary personas**: P1 (retail daily-driver), P2 (wealth tracker) secondary, P3 (security-minded) tertiary.

## 2. Primary screens & navigation graph

```
HomeTab (root)
  ├── Tap net-worth card        → switchTab(.wealth, route: .root)
  ├── Tap account card          → switchTab(.accounts, route: .accountDetail(id))
  ├── Tap quick-action: Scan    → present .qrScanner modal (on Transactions tab)
  ├── Tap quick-action: UPI ID  → switchTab(.transactions, route: .sendMoney(kind: .upi))
  ├── Tap quick-action: Bank    → switchTab(.transactions, route: .sendMoney(kind: .bank))
  ├── Tap quick-action: Bills   → switchTab(.transactions, route: .billsHome)
  ├── Tap quick-action: Recharge→ switchTab(.transactions, route: .rechargeHome)
  ├── Tap quick-action: Travel  → switchTab(.transactions, route: .travelHome)
  ├── Tap notification bell     → push(.notificationsList)
  ├── Tap offer card            → deep-link per offer
  └── Tap upcoming bill widget  → switchTab(.accounts, route: .savedBill(id))

pushes (within Home's own NavigationStack):
  ├── .notificationsList → list with mark-read, tap-through to deep links
```

Home **does not own** any payment flows — it deep-links into the Transactions tab. This keeps each tab single-purpose.

### Route enum

```swift
enum HomeRoute: Hashable {
    case root
    case notificationsList
    case notificationDetail(id: UUID)
}
```

No modal sheets owned by Home itself (QR scanner sheet is on Transactions).

## 3. Feature list

### MVP (P0)

| # | Feature | Notes |
|---|---|---|
| H-M1 | Header: greeting + avatar + notification bell (unread badge) | Greeting varies by time of day ("Good morning, Rohan") |
| H-M2 | Net-worth hero card | Reuses [DashboardViewModel](../../FinVault/FinVault/Presentation/Dashboard/DashboardViewModel.swift) chart logic; wraps into `HomeTabView` as a hero; tap → switch to Wealth tab |
| H-M3 | Quick-actions grid (3×2 or 3×3) | 6–9 tiles: Scan & Pay, UPI ID, Bank, Contact, Recharge, Bills, Travel, Request, More |
| H-M4 | Accounts strip (horizontal scroll, 3 cards) | Shows 3 primary bank accounts; reuses account card from existing Dashboard |
| H-M5 | Upcoming bills widget (collapsed card) | Shows next 1–3 bills due in 7 days; tap → Accounts → saved bill detail |
| H-M6 | Recent beneficiaries row | Horizontal avatars of 5 most-recent payees; tap → pre-filled UPI send on Transactions |
| H-M7 | Offers strip (optional, dismissible) | 1–3 offers; dismissable; reuses `OffersRepository` |
| H-M8 | Pull-to-refresh | Re-runs `LoadHomeSnapshotUseCase` |
| H-M9 | Empty / loading / error states | Per [02-ux-design-system.md](../02-ux-design-system.md) |
| H-M10 | Notifications list screen | Linear list, mark-read, tap-through |
| H-M11 | Hide-amounts respect | When `UserPreferences.hideAmounts == true`, hero amount + account balances render as `₹••••••` |

### Future / Stretch (P1–P2)

| # | Feature | Notes |
|---|---|---|
| H-S1 | Personalised greeting + last-visit insight ("You paid 3 bills this week") | LLM-free; deterministic rules on `PaymentsRepository.history` |
| H-S2 | Spend pulse (today's spend vs 7-day avg) | Mini bar next to hero; taps → Transactions history with date filter |
| H-S3 | Smart reminders widget (low balance, card due, SIP upcoming) | Rule-based, not ML |
| H-S4 | Widgets (iOS Home Screen widget showing net worth) | WidgetKit |
| H-S5 | Live Activities for in-progress bill payments | ActivityKit |
| H-S6 | Personalised offers ranked by category affinity | Still deterministic; on-device only |
| H-S7 | "Hide numbers" quick-gesture (long-press on hero) | Temporary override, not persisted |

## 4. UX references

> Review and confirm URLs before implementation.

| # | App / Shot | What to borrow | URL |
|---|---|---|---|
| 1 | Paytm Home (India) | Quick-actions grid density; category-chip row above it | _(user to confirm)_ |
| 2 | PhonePe Home (India) | Greeting + scan CTA prominence; recent-people avatars | _(user to confirm)_ |
| 3 | CRED Home (India) | Card presentation style; hero elevation; soft gradient surfaces | _(user to confirm)_ |
| 4 | Dribbble — "fintech home quick actions ios" | Tile layout + iconography inspiration | _(user to confirm)_ |

**Pattern notes**: do **not** borrow Paytm's dense ad-strip or video ribbons. FinVault stays calm; offers strip is at most three items, below the fold. Hero card leads with the single most important number (net worth), not promotional content.

## 5. Wireframe sketches

### Home root (iPhone portrait)

```
┌─────────────────────────────────────────────┐
│ ┌──┐  Good morning, Rohan               🔔₃ │  ← 56pt header
│ │RS│                                         │
│ └──┘                                         │
├─────────────────────────────────────────────┤
│                                             │
│  ┌─────────────────────────────────────┐   │
│  │ Net worth                   ↗ +1.8% │   │  ← H-M2 hero (tap → Wealth)
│  │ ₹18,42,350                          │   │     ~160pt high
│  │ ─────────── [sparkline 30d] ──────  │   │
│  │ Today  ₹+4,210          View wealth │   │
│  └─────────────────────────────────────┘   │
│                                             │
│  ┌──────┬──────┬──────┬──────┬──────┐      │
│  │ Scan │ UPI  │ Bank │ Bill │ Rchg │      │  ← H-M3 (first row of grid)
│  │  QR  │  ID  │      │      │      │      │
│  └──────┴──────┴──────┴──────┴──────┘      │
│  ┌──────┬──────┬──────┬──────┬──────┐      │
│  │Train │Flight│Reqst │Saved │ More │      │
│  └──────┴──────┴──────┴──────┴──────┘      │
│                                             │
│  ── Accounts ──────────────────────────    │  ← H-M4 (horizontal)
│  ┌────┐ ┌────┐ ┌────┐                      │
│  │HDFC│ │ICICI│ │Axis│  (swipe)            │
│  │ ₹…  │ │ ₹… │ │ ₹…│                     │
│  └────┘ └────┘ └────┘                      │
│                                             │
│  ── Upcoming ──────────────────────────    │  ← H-M5 (1–3 bills in 7d)
│  ⚡ BESCOM  · due in 2 days        ₹1,240  │
│  📺 Tata Sky · due in 5 days       ₹580    │
│                                             │
│  ── Recent people ─────────────────────    │  ← H-M6 (~5 avatars)
│  ○ ○ ○ ○ ○                                 │
│                                             │
│  ── Offers ────────────────────────────    │  ← H-M7 (dismissible)
│  ┌─────────────────────────────────┐       │
│  │ 💳 5% cashback on bill payments │ ✕    │
│  └─────────────────────────────────┘       │
└─────────────────────────────────────────────┘
```

### Notifications list

```
┌───────────────────────────────────────────┐
│ ‹ Notifications              Mark all ✓  │
├───────────────────────────────────────────┤
│ ● Payment received  · ₹500 from Anita   │
│   2h ago                                  │
│ ● BESCOM bill is due in 2 days          │
│   5h ago                                  │
│ ○ SIP of ₹5,000 invested                │
│   Yesterday                               │
│ ...                                       │
└───────────────────────────────────────────┘
```

### Empty / error states

- **Empty (first launch)**: greeting + "Let's set up your first account" CTA → Profile → Link account.
- **Error**: `ErrorView` with retry; upcoming-bills widget, accounts strip, and offers strip can fail independently (per-section error state).

## 6. Data needs

See [04-data-model.md](../04-data-model.md). Home-specific summary:

### Entities consumed
`Account` (existing), `PortfolioSnapshot` (via `LoadHomeSnapshotUseCase`), `SavedBill` (for upcoming-bills widget), `Beneficiary` (recent-people row), `Offer`, `Notification`.

### Use case
- `LoadHomeSnapshotUseCasing` (new) — composes: `LoadDashboardUseCase` (existing) + `BillersRepository.savedBills()` filtered to 7-day window + `BeneficiariesRepository.favourites()` + `OffersRepository.activeOffers()` + `NotificationsRepository.unreadCount()`. Returns a `HomeSnapshot` struct.

```swift
struct HomeSnapshot: Sendable, Equatable {
    let greeting: String
    let avatarInitials: String
    let unreadNotifications: Int
    let netWorth: Money
    let netWorthDelta: Money
    let netWorthDeltaPercent: Double
    let netWorthTrend: [BalancePoint]
    let accounts: [Account]
    let upcomingBills: [SavedBill]
    let recentPayees: [Beneficiary]
    let offers: [Offer]
}
```

### Repositories
Reuses `AccountsRepository` (existing), new: `BillersRepository`, `BeneficiariesRepository`, `OffersRepository`, `NotificationsRepository`.

## 7. Security hooks

- No sensitive flow originates on Home — it's read-only + routing. Therefore: **no biometric prompt on tab enter**.
- Amount display respects global `hideAmounts` preference (see [03-security-and-compliance.md](../03-security-and-compliance.md)).
- Sensitive screen marker: Home is not marked sensitive, but amounts are. Screen-capture listener applies globally.
- Audit: no new audit events originate here (navigation only).

## 8. Edge cases & states

| State | Cause | Behaviour |
|---|---|---|
| First-launch empty | No accounts linked | Show onboarding nudge hero; hide other sections |
| Net worth failed | Portfolio repo error | Hero shows `ErrorView` with retry; other sections render independently |
| No upcoming bills | Query returns empty | Hide widget (don't show empty placeholder) |
| No recent payees | Query returns empty | Hide row |
| Offers empty or dismissed | — | Hide strip |
| Notifications bell badge shows 0 | — | Hide badge (don't render `0`) |
| Offline | No cached data | Show cached snapshot with banner "Offline · Showing last synced data at 4:32 PM" |
| Hide-amounts ON | User preference | All `₹` values → `₹••••••`; sparkline keeps shape |
| Backgrounded > 30s | Re-auth | Biometric prompt on re-foreground; tab state preserved; path reset to root |

## 9. Accessibility & localisation

- Net-worth hero: VoiceOver reads "Net worth, eighteen lakh forty-two thousand three hundred fifty rupees, up one point eight percent today. Button. Tap to open Wealth tab."
- Each quick-action tile: labelled with its action verb, not the icon (e.g. "Scan and pay" not "QR icon").
- Upcoming-bills widget: each row is its own VoiceOver unit with status + amount + due copy.
- Dynamic Type: hero number uses `.largeTitle` with `.minimumScaleFactor(0.6)` so Accessibility3 still renders.
- English-only MVP; strings in `Localizable.strings` for future translations.

## 10. Acceptance criteria (MVP)

A reviewer should be able to verify:

- [ ] Open app, unlock, tab bar has 5 tabs with Home selected.
- [ ] Home header shows greeting + avatar initials.
- [ ] Notification bell shows unread badge (from fixture).
- [ ] Net-worth hero shows ₹ value + day delta + percent + 30-day sparkline.
- [ ] Tapping hero switches to Wealth tab.
- [ ] Quick-actions grid has ≥ 8 tiles; tapping any tile navigates to the correct tab with correct deep-link route.
- [ ] Accounts strip shows 3 cards with balances; swipeable; tap opens Account Detail in Accounts tab.
- [ ] Upcoming-bills widget renders when fixture has bills due within 7 days.
- [ ] Recent-people row shows 5 avatars; tap opens pre-filled UPI send on Transactions tab.
- [ ] Offers strip dismissible; dismissal persists across app launches.
- [ ] Pull-to-refresh re-fetches.
- [ ] Error state shows on forced failure (via launch arg); retry works.
- [ ] Hide-amounts toggle (set from Profile) masks hero and account balances immediately.
- [ ] Backgrounding app > 30s and returning re-prompts biometric; Home stays the selected tab post-unlock.
- [ ] VoiceOver walkthrough reaches every interactive element with sensible labels.
- [ ] Dynamic Type at Accessibility3 does not break layout.
- [ ] Dark mode parity (tokens from design system).

## 11. Open questions

1. Should quick-actions order be static or personalised by usage frequency? (Default: static for MVP; personalisation P1.)
2. Upcoming-bills window: 7 days fixed or configurable? (Default: 7d fixed.)
3. "More" tile — opens a sheet with all actions, or opens Transactions tab root? (Default: sheet with overflow grid, because all actions live on Transactions anyway.)
4. Offers strip position — above or below upcoming bills? (Default: below — offers are opportunistic, bills are urgent.)
5. Should net-worth hero include all-time return alongside day delta, or only day? (Default: day only on Home; all-time on Wealth tab.)
