---
doc: tabs/40-tab-accounts
status: draft
owner: product
last-updated: 2026-04-20
---

# Accounts Tab

## 1. Purpose & user story

> *As Rohan, the Accounts tab is where I check what I have and what I owe — bank balances, credit card dues, saved bills, and anything on autopay. As Priya, it's where I glance at credit-card utilisation and statement cycles. As Arjun, it's where I confirm sensitive fields are properly masked and autopay mandates are honest about limits and frequency.*

Accounts is the **"what do I own / what do I owe"** tab. Read-heavy with a few actionable drill-downs: pay a credit card bill (routes to Transactions), create/revoke an autopay mandate, reveal a card PAN for legitimate use.

**Primary personas**: P1 (daily), P3 (audit-minded), P2 (secondary).

## 2. Primary screens & navigation graph

```
AccountsTab (root)
  ├── Bank accounts section
  │    └── Tap account → push(.accountDetail(id))            ← EXISTING AccountDetailView, reused
  ├── Credit cards section
  │    └── Tap card → push(.cardDetail(id))
  │         ├── Reveal PAN (biometric) → in-place reveal, auto-mask 15s
  │         ├── Pay now → switchTab(.transactions, route: .billsHome(category: .creditCard, prefill: cardRef))
  │         └── View mini statement → push(.cardStatement(id))
  ├── Bill management → push(.billsManagement)
  │    ├── Saved bills list
  │    ├── Upcoming calendar view
  │    ├── Tap saved bill → push(.savedBillDetail(id))
  │    │    ├── Pay now → switchTab(.transactions, route: .billFetch(billerID))
  │    │    ├── Create autopay → present(.autopayCreate(billID))
  │    │    └── Revoke autopay → confirm → biometric → audit
  │    └── "Add biller" → switchTab(.transactions, route: .billsHome)
  ├── Autopay mandates → push(.mandatesList)
  │    └── Tap mandate → push(.mandateDetail(id))
  └── Statements → push(.statementsList)
       └── Tap → push(.statementDetail(id))  (mocked PDF preview / share)
```

### Route enum

```swift
enum AccountsRoute: Hashable {
    case root
    case accountDetail(id: UUID)              // existing view, reused
    case cardDetail(id: UUID)
    case cardStatement(cardID: UUID)
    case billsManagement
    case savedBillDetail(id: UUID)
    case mandatesList
    case mandateDetail(id: UUID)
    case statementsList
    case statementDetail(id: UUID)
}

enum AccountsSheet: Identifiable, Hashable {
    case autopayCreate(billID: UUID)
    case revealPANGate(cardID: UUID)   // optional: biometric prompt can be implicit
    var id: Self { self }
}
```

## 3. Feature list

### MVP (P0)

| # | Feature | Notes |
|---|---|---|
| A-M1 | Tab root with three sections: Bank accounts, Credit cards, Bill management entry | Stack or sections in one scroll |
| A-M2 | Bank accounts list (reuses existing `Account` + `AccountDetailView`) | Balance, last-4, kind label |
| A-M3 | Account detail (existing) | Untouched; same flagship polish |
| A-M4 | Credit cards list with CRED-style card visuals | Gradient background from `GradientHint`; last-4 shown |
| A-M5 | Card detail | Outstanding / available / min due / total due / due date / reward points; recent transactions |
| A-M6 | Reveal PAN (biometric-gated) | Auto-masks after 15s; audit `cardPANRevealed` |
| A-M7 | Pay now CTA on card detail | Deep-links to Transactions → Bills → credit card category with card prefilled |
| A-M8 | Mini statement on card detail | Last 10 transactions; tap → transaction detail on Transactions tab |
| A-M9 | Card statement list screen | Monthly statements; mocked PDF download CTA |
| A-M10 | Bill management root: saved bills list + upcoming calendar | Calendar shows dots for dues; tap date → list of bills due that day |
| A-M11 | Saved bill detail | Biller info + last 3 payments + autopay status |
| A-M12 | Autopay mandate creation flow | Pick max amount, frequency, start/end date; biometric; audit `autopayCreated` |
| A-M13 | Autopay mandate list + detail + revoke | Biometric on revoke; audit `autopayRevoked` |
| A-M14 | Statements list (per account / per card) | Mocked; share sheet from PDF placeholder |
| A-M15 | Empty state for each section | No accounts / no cards / no bills saved |
| A-M16 | Hide-amounts respected across tab | Masks balances, dues, credit limits |
| A-M17 | Pull-to-refresh on tab root | Re-runs `LoadAccountsOverviewUseCase` |

### Future / Stretch (P1–P2)

| # | Feature | Notes |
|---|---|---|
| A-S1 | Card freeze / unfreeze (mocked) | Adds `cardFrozen` audit; CTA on card detail |
| A-S2 | Set / change spending limits per card | Profile linkage |
| A-S3 | Virtual card generation (mocked) | Separate PAN/CVV for online |
| A-S4 | Rewards catalogue (mocked) | Points-based catalogue; no redemption in MVP |
| A-S5 | Credit card EMI conversion (mocked) | UI only |
| A-S6 | Link more bank accounts flow (mocked consent) | Similar to Wealth link flows |
| A-S7 | Cross-account transfers shortcut from account detail | Already possible via Transactions; stretch: deep-link button |
| A-S8 | Statement download as real PDF generation | `PDFKit` rendering |

## 4. UX references

> Review and confirm URLs before implementation.

| # | App / Shot | What to borrow | URL |
|---|---|---|---|
| 1 | CRED — Cards list | Card visuals with gradients; full-width card face on detail | _(user to confirm)_ |
| 2 | Fi Money — Accounts | Compact balance cards; clean empty state | _(user to confirm)_ |
| 3 | Jupiter — Balances | Typography hierarchy for amounts; muted surface | _(user to confirm)_ |
| 4 | Dribbble — "credit card app ios dark" | Gradient card treatment + subtle reflection | _(user to confirm)_ |
| 5 | Apple Wallet — Credit card UX | Masked PAN treatment; reveal interaction | _(user to confirm)_ |

**Pattern notes**: do **not** replicate CRED's marketing-level animation density. Card face animates only on enter/exit; no parallax-on-scroll. Reveal-PAN should feel deliberate: biometric prompt → brief reveal → auto-mask; never a long-lived unmasked state.

## 5. Wireframe sketches

### Accounts root

```
┌───────────────────────────────────────────┐
│ Accounts                                  │
├───────────────────────────────────────────┤
│ Bank accounts                             │
│ ┌──────────────────────────────────────┐ │
│ │ 🏦 HDFC Savings    ···4821           │ │
│ │    ₹52,340                           │ │
│ └──────────────────────────────────────┘ │
│ ┌──────────────────────────────────────┐ │
│ │ 🏦 ICICI Salary    ···0992           │ │
│ │    ₹1,28,500                         │ │
│ └──────────────────────────────────────┘ │
│                                            │
│ Credit cards                              │
│ ┌──────────────────────────────────────┐ │
│ │ [ gradient card face ]               │ │
│ │ HDFC MILLENNIA · VISA                │ │
│ │ •••• •••• •••• 4821                  │ │
│ │ Due ₹12,340 on 28 Apr                │ │
│ └──────────────────────────────────────┘ │
│                                            │
│ Manage bills                   2 due →    │
│                                            │
│ Autopay mandates                 2 →      │
│ Statements                       →        │
└───────────────────────────────────────────┘
```

### Card detail

```
┌─────────────────────────────────────────────┐
│ ‹                                           │
├─────────────────────────────────────────────┤
│ ┌─────────────────────────────────────────┐ │
│ │      [ big gradient card face ]         │ │
│ │      HDFC MILLENNIA                     │ │
│ │      •••• •••• •••• 4821    [ Reveal ] │ │   ← biometric
│ │      Exp 06/27      VISA              │ │
│ └─────────────────────────────────────────┘ │
│                                             │
│ Outstanding   ₹12,340                       │
│ Available     ₹87,660  (of ₹1,00,000)       │
│ Min due       ₹840                          │
│ Due date      28 Apr 2026                   │
│ Rewards       1,820 pts                     │
│                                             │
│ [  Pay now — routes to Bills  ]             │
│                                             │
│ Recent transactions           See all →    │
│ Amazon        ₹1,240    21 Apr             │
│ Zomato        ₹ 620     20 Apr             │
│ ...                                         │
│                                             │
│ [ View statements ]                         │
└─────────────────────────────────────────────┘
```

### Bill management

```
┌───────────────────────────────────────────┐
│ ‹ Manage bills                           │
├───────────────────────────────────────────┤
│ [ calendar strip · dots on due days ]    │
│                                            │
│ Upcoming                                  │
│ ⚡ BESCOM · due 22 Apr · ₹1,240           │
│    Autopay: off                           │
│ 📺 Tata Sky · due 25 Apr · ₹580            │
│    Autopay: on (max ₹800)                 │
│                                            │
│ Saved                                     │
│ ⚡ BESCOM  RR 12345                        │
│ 💳 HDFC Credit card ···4821                │
│ ...                                        │
│                                            │
│ [ + Add biller ] (→ Transactions tab)     │
└───────────────────────────────────────────┘
```

### Autopay mandate create

```
┌───────────────────────────────────────────┐
│ ‹ New autopay                    Save   │
├───────────────────────────────────────────┤
│ Biller       ⚡ BESCOM                    │
│ Consumer no. RR 12345                     │
│                                            │
│ Max amount    [ ₹ 2,000       ]           │
│ Frequency     [ Monthly ▾     ]           │
│ Start date    [ May 1 2026    ]           │
│ End date      [ No end date ▾ ]           │
│                                            │
│ Summary                                   │
│ FinVault will debit up to ₹2,000 on the   │
│ bill due date each month. Disable anytime.│
│                                            │
│ 🔒 Face ID required to create             │
└───────────────────────────────────────────┘
```

## 6. Data needs

See [04-data-model.md](../04-data-model.md). Accounts-specific summary:

### Entities
Reused: `Account`, `Transaction`. New: `CreditCard`, `Statement`, `SavedBill`, `AutopayMandate`, `Biller`.

### Use cases
- `LoadAccountsOverviewUseCasing` — accounts + cards + upcoming bills count
- `LoadCardDetailUseCasing` — card + recent txns + statement period
- `RevealCardPANUseCasing` — biometric-gated PAN return; coordinator auto-masks after 15s
- `LoadSavedBillsUseCasing` — filterable list
- `CreateAutopayMandateUseCasing` / `RevokeAutopayMandateUseCasing` — biometric
- `LoadStatementsUseCasing` / `DownloadStatementUseCasing` — mocked PDF URL

### Repositories
New: `CardsRepository`, `StatementsRepository`, `MandatesRepository`. Reused: `AccountsRepository`, `BillersRepository`, `TransactionsRepository`.

## 7. Security hooks

| Action | Biometric | Audit |
|---|---|---|
| Reveal card PAN | ✅ | `cardPANRevealed` |
| Reveal card CVV (stretch) | ✅ | `cardCVVRevealed` |
| Create autopay mandate | ✅ | `autopayCreated` |
| Revoke autopay mandate | ✅ | `autopayRevoked` |
| Pay now (deep-link out) | Re-auth happens at bill payment step | — (event on Transactions tab) |
| View account / card detail | ❌ | — |
| Download statement (mocked) | ❌ | — |

Card PAN is stored in the Keychain under `.biometricCurrentSet` ACL. `RevealCardPANUseCase` calls `KeychainService.get(for: "card.pan.<id>", prompt:)`. The ViewModel runs a 15-second timer after successful reveal, then re-applies the masked render regardless of scroll state.

Autopay mandate creation screen **must surface** max amount + frequency + duration before biometric — NPCI e-mandate UX requirement (see [03-security-and-compliance.md](../03-security-and-compliance.md)).

Hide-amounts preference masks: account balances, card outstanding / available / min due / total due, rewards balance, saved-bill last paid amount.

## 8. Edge cases & states

| State | Cause | Behaviour |
|---|---|---|
| No accounts | Fresh user | Empty state with "Link a bank account" CTA (→ Profile → Link) |
| No credit cards | Fresh user | Empty state: "Your cards will appear here" |
| No saved bills | Fresh user | Empty state with "Add a biller" CTA (→ Transactions → Bills) |
| Card reveal biometric cancelled | User dismisses | Remain masked; no audit event |
| Card reveal biometric lockout | 3-strike | Show lockout countdown on card detail |
| Mandate create blocked by limit | Amount > account daily limit | Inline error on amount field |
| Statement PDF unavailable | Mocked flag | Disable download button with tooltip |
| Offline | No cached data | `ErrorView` banner per section; cached data if available |
| Hide-amounts | Preference on | All amounts masked |

## 9. Accessibility & localisation

- Card face VoiceOver: "HDFC Millennia, Visa card, ending four eight two one, due twelve thousand three hundred forty rupees on twenty-eighth April."
- Reveal button: "Reveal card number. Biometric authentication required." After reveal: "Card number revealed. Will be hidden in fifteen seconds."
- Mandate summary copy is readable; has `.accessibilityAddTraits(.isStaticText)` and precedes the biometric button in reading order.
- Calendar strip: tappable dates have accessibility labels like "22 April, one bill due, one thousand two hundred forty rupees".
- Dynamic Type clamped on card face to prevent overflow; mini statement uses smaller type that scales freely.

## 10. Acceptance criteria (MVP)

- [ ] Tab opens to sections: Bank accounts, Credit cards, Manage bills, Autopay, Statements.
- [ ] Bank accounts list renders from existing fixtures; tap → existing `AccountDetailView` (unchanged).
- [ ] Credit cards list renders 3 cards with gradient faces.
- [ ] Card detail shows outstanding / available / min due / total due / due date / rewards.
- [ ] Reveal PAN prompts biometric; on success shows PAN, hides after 15s; audit event written.
- [ ] Pay now on card detail switches to Transactions tab with credit-card bill category pre-selected.
- [ ] Mini statement shows last 10 card transactions; tap opens transaction detail.
- [ ] Statements list shows at least one statement per account/card; download button triggers share sheet with mocked PDF placeholder.
- [ ] Bill management shows upcoming calendar + saved bills list.
- [ ] Autopay mandate create flow collects max amount + frequency + dates; biometric; audit event.
- [ ] Mandate revoke prompts biometric; audit event; status flips.
- [ ] Empty states appear for no-accounts / no-cards / no-bills.
- [ ] Hide-amounts masks every ₹ on the tab.
- [ ] Dark mode + Dynamic Type (Accessibility3) render correctly.
- [ ] VoiceOver walkthrough reaches every interactive element.
- [ ] Flagship transfer test still passes.

## 11. Open questions

1. Card PAN storage: Keychain-first (current default) or never-stored for MVP (fetch-on-reveal from stubbed remote)? (Default: Keychain — simpler; note migration path in `03`.)
2. Should card detail "Pay now" open a full bill payment sheet without leaving the tab, or deep-link into Transactions? (Default: deep-link — keeps payment logic in one place.)
3. Calendar widget — full month grid or horizontal strip? (Default: strip in MVP; full calendar P1.)
4. Autopay: allow modifying an existing mandate, or only revoke-and-recreate? (Default: revoke + create in MVP; edit P1.)
5. Show real-time card balance refresh, or cached? (Default: cached with last-refreshed timestamp; pull-to-refresh to update.)
