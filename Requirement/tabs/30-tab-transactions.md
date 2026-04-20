---
doc: tabs/30-tab-transactions
status: draft
owner: product
last-updated: 2026-04-20
---

# Transactions Tab (a.k.a. "Pay")

## 1. Purpose & user story

> *As Rohan, this is where I actually pay things. Scan, UPI, bill, recharge, book a train, or transfer to a bank — and review everything I've paid. As a reviewer, this is where FinVault's flagship transfer flow lives alongside the breadth of a super-app.*

The Transactions tab absorbs the existing FinVault flagship account-to-account transfer flow and adds five other categories: QR/UPI payments, collect requests, bill payments, mobile recharge, and travel (train + flight). It is also the home of unified transaction history.

The tab label in the UI is **"Pay"** (compact, action-first); internally we keep the code & doc name as "Transactions".

**Primary personas**: P1 (daily-driver). P3 (security-minded) via payment-flow re-auth.

## 2. Primary screens & navigation graph

```
TransactionsTab (root)
  ├── Hero row: [ Scan & Pay ] [ To UPI ID ] [ To Bank ] [ To Contact ]
  ├── Category rows:
  │    ├── Bills       → push(.billsHome)
  │    ├── Recharge    → push(.rechargeHome)
  │    ├── Travel      → push(.travelHome)
  │    └── Request     → push(.requestMoney)
  ├── Recent payees + recent transactions
  └── "See all history" → push(.historyAll)

Send money paths:
  ├── Scan & Pay         → present(.qrScanner)           → .sendMoneyReview
  ├── To UPI ID          → push(.sendMoneyUPI)           → biometric → receipt
  ├── To Contact         → push(.sendMoneyContact)       → UPI lookup → .sendMoneyUPI
  ├── To Bank (flagship) → present(.transfer)            ← EXISTING FLOW, UNCHANGED
  └── Request money      → present(.requestMoney)

Bills:
  ├── billsHome (categories grid)
  │    └── Tap category → push(.billersList(category))
  │         └── Tap biller → push(.billFetch(billerID))
  │              └── fetch → present(.billPaymentFlow(billID))
  │                           → amount review → biometric → receipt

Recharge:
  ├── rechargeHome (phone input + saved numbers)
  │    └── Enter → detect operator → push(.rechargePlans(operatorID))
  │         └── Tap plan → present(.rechargeCheckout(planID))
  │              → biometric → receipt

Travel:
  ├── travelHome (Train | Flight tabs)
  │    ├── Train → push(.trainSearch)
  │    │           → push(.trainResults(query))
  │    │                → push(.trainBookingReview(optionID, class))
  │    │                     → biometric → receipt
  │    └── Flight → push(.flightSearch) → push(.flightResults) → push(.flightBookingReview) → biometric → receipt

History:
  ├── historyAll (filterable list)
  │    └── Tap item → push(.transactionDetail(id))
```

### Route enum

```swift
enum TransactionsRoute: Hashable {
    case root
    case sendMoneyUPI(prefill: UPIPrefill? = nil)
    case sendMoneyContact
    case requestMoney
    case billsHome
    case billersList(category: Biller.Category)
    case billFetch(billerID: UUID)
    case rechargeHome
    case rechargePlans(operatorID: UUID, phone: String)
    case travelHome
    case trainSearch
    case trainResults(query: TrainSearchQuery)
    case trainBookingReview(optionID: UUID, classCode: String)
    case flightSearch
    case flightResults(query: FlightSearchQuery)
    case flightBookingReview(optionID: UUID)
    case historyAll(filter: PaymentsRepositorying.Filter? = nil)
    case transactionDetail(id: UUID)
}

enum TransactionsSheet: Identifiable, Hashable {
    case qrScanner
    case transfer                         // existing flagship — reused, unchanged
    case billPaymentFlow(billID: UUID)
    case rechargeCheckout(planID: UUID, phone: String)
    case bookingConfirmation(bookingID: UUID)
    case sendMoneyReview(intent: PaymentIntent)  // for QR-originated or contact-originated sends
    var id: Self { self }
}
```

## 3. Feature list

### MVP (P0)

| # | Feature | Notes |
|---|---|---|
| T-M1 | Tab root layout: hero action row + category cards + recent activity | Compact, scroll-friendly |
| T-M2 | **Scan & Pay** — real AVFoundation QR scanner | Permissions flow; torch toggle; cancel; post-scan → review |
| T-M3 | UPI intent parsing | Parses `upi://pay?pa=...&pn=...&am=...&tn=...`; handles missing fields; validates VPA format |
| T-M4 | Send to UPI ID form | VPA entry + validate + resolve name (mocked) + amount + note + biometric |
| T-M5 | Send to Contact | Contact picker (no contacts entitlement in MVP — use fixture list) → UPI lookup → send |
| T-M6 | **Flagship transfer (To Bank)** — existing flow | Unchanged. Presented as sheet from Transactions root |
| T-M7 | Request money (UPI collect request) | Mocked; audit event; success screen |
| T-M8 | Bills home — category grid | 13 categories per [04-data-model.md](../04-data-model.md) |
| T-M9 | Biller list per category | Search + sort; region filter for electricity/water |
| T-M10 | Bill fetch + review + pay | Consumer number → fetch (mocked) → amount editable/non-editable → biometric → receipt |
| T-M11 | Saved bills list | Shown on bills home; tap to repay |
| T-M12 | Recharge home — phone input with operator detection | Prefix table; user override via operator picker |
| T-M13 | Recharge plan browser | Category chips (Popular / Data / Unlimited / Talktime / Roaming / One-time); sort by amount |
| T-M14 | Recharge checkout | Plan summary + biometric → receipt |
| T-M15 | Travel home — Train / Flight segmented | Inline within tab |
| T-M16 | Train search — station picker | Search-as-you-type across fixture stations |
| T-M17 | Train results + class availability | Mocked listing; tap class → review |
| T-M18 | Train booking review + passenger entry | 1–4 passengers, name + age + berth preference; biometric → mocked PNR |
| T-M19 | Flight search — airport picker, date, passengers, class | Roundtrip toggle (stretch: show one-way MVP only, RT P1) |
| T-M20 | Flight results + fare selection | Sort: cheapest / fastest / earliest; filters P1 |
| T-M21 | Flight booking review + passenger entry | Similar to train; biometric → mocked booking ref |
| T-M22 | Booking confirmation sheet | Reference number + passenger list + fare + share (native share sheet) |
| T-M23 | **All transactions history** | Unified list of `PaymentReceipt`; filter by date range / kind / account |
| T-M24 | Transaction detail | Full receipt + share + raise issue (mocked) |
| T-M25 | Post-payment success animation + haptic | Matches existing flagship polish |
| T-M26 | Receipt audit entry | Every completed payment writes appropriate `AuditEvent.Kind` |
| T-M27 | Hide-amounts respected | Masks amounts in history + review screens |

### Future / Stretch (P1–P2)

| # | Feature | Notes |
|---|---|---|
| T-S1 | Split bill (P2P) | Group, per-person share calculation |
| T-S2 | Scheduled payment (pay later) | Local notification + pending state |
| T-S3 | Biller auto-fetch when due (mocked webhook) | Home widget integration |
| T-S4 | Recharge reminder (before expiry) | Local notification |
| T-S5 | Train booking: Tatkal window warning, class fallback | Logic layer |
| T-S6 | Flight fare calendar (±3 days) | Chart-based fare viewer |
| T-S7 | Cross-border UPI (UPI Global) | Feature flag |
| T-S8 | Transaction tagging / categorisation | User-defined tags for search |
| T-S9 | Export history CSV | Share-sheet export |
| T-S10 | Refund / dispute flow | `RefundUseCase` + audit |
| T-S11 | Scan-to-pay offline queue | Retry when online (requires persistent pending state) |

## 4. UX references

> Review and confirm URLs before implementation.

| # | App / Shot | What to borrow | URL |
|---|---|---|---|
| 1 | PhonePe — Scanner | Full-bleed camera view; rounded reticle; torch FAB; gallery picker (stretch) | _(user to confirm)_ |
| 2 | GPay — Send Money | VPA-first input; resolved-name confirmation card above biometric | _(user to confirm)_ |
| 3 | Paytm — Bills grid | Category density; icon treatment; "recent bills" row | _(user to confirm)_ |
| 4 | Cleartrip / MakeMyTrip — Train search | Station typeahead; clean result cards with class pills | _(user to confirm)_ |
| 5 | Dribbble — "payment success screen fintech" | Success celebration subtle; not gif-heavy | _(user to confirm)_ |
| 6 | CRED — Pay | Clean history list; date-grouped sections | _(user to confirm)_ |

**Pattern notes**: QR scanner stays minimal — only reticle + torch + cancel. No overlays for AR, no OCR of business cards. Success screens do **not** have confetti; one checkmark + haptic + auto-dismiss (matches existing flagship polish).

## 5. Wireframe sketches

### Tab root

```
┌───────────────────────────────────────────┐
│ Pay                                 🔔    │
├───────────────────────────────────────────┤
│ ┌────┐ ┌────┐ ┌────┐ ┌────┐              │
│ │Scan│ │UPI │ │Bank│ │Cntc│              │  ← hero row
│ │    │ │ ID │ │    │ │    │              │
│ └────┘ └────┘ └────┘ └────┘              │
│                                           │
│ Categories                                │
│ [ 💡 Bills ]   [ 📱 Recharge ]            │
│ [ 🚂 Train ]   [ ✈ Flight ]               │
│ [ 🤝 Request money ]                      │
│                                           │
│ Recent                                    │
│ ● ● ● ● ●   (payee avatars)              │
│                                           │
│ Recent transactions          See all →    │
│ 🚂 Train booking    ₹ 1,850   Today       │
│ ⚡ BESCOM           ₹ 1,240   Today       │
│ → Rohit            ₹ 300     Yesterday    │
│ ...                                       │
└───────────────────────────────────────────┘
```

### QR scanner

```
┌───────────────────────────────────────────┐
│ [ ╳ cancel ]                        [ ⚡ ] │   ← torch FAB
│                                            │
│                                            │
│         ┌────────────────────┐             │
│         │                    │             │
│         │   [ reticle ]      │             │
│         │                    │             │
│         │                    │             │
│         └────────────────────┘             │
│                                            │
│   Align the QR inside the frame           │
│                                            │
│   [ Pick from gallery (stretch) ]         │
└───────────────────────────────────────────┘
```

### Send money UPI (after scan or manual)

```
┌───────────────────────────────────────────┐
│ ‹ Pay to UPI                             │
├───────────────────────────────────────────┤
│  ○  Anita Sharma                          │
│     anita@okaxis                          │
│     Verified ✓                            │
│                                            │
│  Amount                                    │
│  ₹  [ 1,250.00        ]                    │
│                                            │
│  Note (optional)                           │
│  [ dinner split                   ]        │
│                                            │
│  From                                      │
│  • HDFC ···4821  ₹52,340                   │
│                                            │
│  [ Pay ₹1,250 securely ]                  │
│  🔒 Face ID will be required              │
└───────────────────────────────────────────┘
```

### Bills home

```
┌───────────────────────────────────────────┐
│ ‹ Bills                            🔍    │
├───────────────────────────────────────────┤
│ Saved                                     │
│ ⚡ BESCOM  RR 12345  due 22 Apr  ₹1,240   │
│ 📺 Tata Sky  0987… · ₹580                 │
│                                            │
│ Categories                                 │
│ ⚡ Electricity    📺 DTH                   │
│ 🔥 Gas            🫗 Water                  │
│ 🛢 LPG           🌐 Broadband              │
│ 📞 Postpaid       🛡 Insurance             │
│ 💳 Credit card    🎓 Education fees        │
│ 🏛 Municipal tax  🏠 Rent                  │
│ 📺 Subscriptions                          │
└───────────────────────────────────────────┘
```

### Recharge plans

```
┌───────────────────────────────────────────┐
│ ‹ Jio prepaid · +91 98••• 3210           │
├───────────────────────────────────────────┤
│ [ Popular ] [ Data ] [ Unlmtd ] [ Talk… ] │
├───────────────────────────────────────────┤
│ ₹299                              28 days │
│ 1.5 GB/day · Unlimited calls · 100 SMS/d  │
│ [ Recharge ]                              │
│ ─────                                      │
│ ₹479                              56 days │
│ 2 GB/day · Unlimited calls · 100 SMS/d    │
│ [ Recharge ]                              │
│ ...                                        │
└───────────────────────────────────────────┘
```

### Train results

```
┌───────────────────────────────────────────┐
│ ‹ BLR → NDLS · 22 Apr 2026               │
├───────────────────────────────────────────┤
│ 12627 · Karnataka Express                 │
│ 19:20 → 06:40 (+2)    35h 20m             │
│ [ 3A  WL 14  ₹1,850 ]  [ 2A  Avbl 4  ... ]│
│ [ SL  Avbl 42 ₹720  ]                     │
│ ─────                                      │
│ 12649 · Sampark Kranti                    │
│ ...                                        │
└───────────────────────────────────────────┘
```

### History (unified)

```
┌───────────────────────────────────────────┐
│ ‹ All transactions        Filter ▾       │
├───────────────────────────────────────────┤
│ Today                                      │
│ 🚂 Train — Karnataka Exp   ₹ -1,850       │
│ ⚡ BESCOM                  ₹ -1,240       │
│                                            │
│ Yesterday                                  │
│ → Rohit Kumar              ₹ -300         │
│ ← Salary (HDFC)            ₹ +82,000      │
│ ...                                        │
└───────────────────────────────────────────┘
```

## 6. Data needs

See [04-data-model.md](../04-data-model.md). Transactions-specific summary:

### Entities
`PaymentIntent`, `PaymentReceipt`, `Biller`, `SavedBill`, `MobileOperator`, `RechargePlan`, `TrainStation`, `Airport`, `TrainSearchQuery`, `TrainOption`, `FlightSearchQuery`, `FlightOption`, `TravelBooking`, plus existing `Account`, `Transaction`, `Beneficiary`.

### Use cases (new)
- `ScanQRUseCasing` — parse payload → `PaymentIntent`
- `PayViaUPIUseCasing` — execute UPI send; biometric + attestation
- `RequestMoneyUseCasing` — collect request; mocked
- `PayBillUseCasing` — fetch + pay; biometric + attestation
- `RechargeUseCasing` — plan recharge; biometric
- `SearchTrainsUseCasing` / `BookTrainUseCasing`
- `SearchFlightsUseCasing` / `BookFlightUseCasing`
- `LoadTransactionHistoryUseCasing` — unified filter

### Use cases (reused)
- `SubmitTransferUseCasing`, `OTPUseCasing` — flagship transfer, untouched

### Repositories
`PaymentsRepository`, `BillersRepository`, `OperatorsRepository`, `TrainsRepository`, `FlightsRepository`, `BookingsRepository`, plus existing `AccountsRepository`, `TransactionsRepository`, `AuditLogRepository`.

## 7. Security hooks

Every outgoing payment follows the matrix in [03-security-and-compliance.md](../03-security-and-compliance.md):

| Flow | Biometric | OTP | App Attest | Audit |
|---|---|---|---|---|
| Scan & Pay (UPI) | ✅ | — | ✅ | `qrScanned` + `upiPayment` |
| Send to UPI ID | ✅ | — | ✅ | `upiPayment` |
| Send to Contact | ✅ | — | ✅ | `upiPayment` |
| Flagship bank transfer | ✅ | ✅ | ✅ | `transferExecuted` (existing) |
| Request money | ✅ | — | — | `collectRequest` |
| Bill payment | ✅ | — | ✅ | `billPayment` |
| Recharge | ✅ | — | — | `rechargePurchase` |
| Train / flight booking | ✅ | — | ✅ | `travelBooking` |
| Save a beneficiary (during send) | ✅ | — | — | `beneficiaryAdd` |

### QR payload safety
- Parse as UPI URL schema only; reject any other scheme.
- Display resolved payee name + VPA + amount (if embedded) **before** biometric prompt.
- If QR embeds amount, user cannot change it (prevents phishing via editable amount).
- If QR is older than 5 minutes (stretch: uses `tr` txn-ref timestamp), surface "This QR may be stale" warning.
- Reject QR with amount > ₹1,00,000 (configurable in Profile → Payments; surface max-limit error).

### Camera permission
- If `AVCaptureDevice.authorizationStatus == .notDetermined` → request in the scanner screen.
- If `.denied` or `.restricted` → render `.permissionDenied` state with copy + "Open Settings" button using `UIApplication.openSettingsURLString`.
- Simulator has no camera → show `.noCameraAvailable` state with copy "Scanner requires a device. Try 'Pay to UPI ID' instead."

### Screen-record / screenshot handling
All review screens (with amount + payee) mark themselves sensitive; existing blur overlay triggers on background. Amounts mask when `hideAmounts` is on.

## 8. Edge cases & states

| State | Cause | Behaviour |
|---|---|---|
| Camera permission denied | iOS setting | Permission-denied screen with deep-link to Settings |
| QR not recognised | Payload invalid | Toast + retry; audit `qrScanned` outcome=`.failed` |
| VPA not resolvable | Mocked fail | Inline form error; "This UPI ID could not be verified" |
| Insufficient balance | Account balance < amount | Inline error on review; disabled pay CTA |
| Daily limit exceeded | User pref threshold | Block with copy + "Change limit in Profile → Payments" |
| Biometric cancelled | User dismisses | Return to review; no state change |
| Biometric locked out | 3-strike (existing) | Lockout screen; countdown |
| Attestation degraded | Simulator | Non-blocking banner on review; payment still proceeds in MVP |
| Network error during bill fetch | Simulated | `ErrorView` in bill fetch screen; retry |
| Train search: no trains | Query returns empty | `EmptyStateView` "No trains found on this route for this date. Try nearby dates." |
| Flight search: no flights | Query returns empty | `EmptyStateView` with "Try another date" |
| Booking conflict | Mocked (random in test mode) | Failure sheet + retry |
| Hide-amounts | Preference | All amounts in review / history / detail masked |
| Backgrounding mid-flow | Re-auth | Reset path to Transactions root after unlock; sheet dismissed |

## 9. Accessibility & localisation

- Scanner screen: VoiceOver describes "Align the QR code inside the frame. Torch button. Cancel button." Camera preview itself has `accessibilityHidden`.
- Review screens: announce payee name + amount + source account in one logical group; biometric button has label "Pay with Face ID" or "Pay with Touch ID" based on availability.
- Success screen: announces success + reference number; auto-dismissal still usable via VoiceOver focus gesture.
- Bills / recharge / travel forms: every input labelled; validation errors surface to VoiceOver via `.accessibilityLabel`.
- Numeric pickers (amount, passenger count) use native steppers or number pad; Dynamic Type clamped via `minimumScaleFactor` on large fields.
- Disabled actions (e.g. Pay CTA before amount entered) announce their state.

## 10. Acceptance criteria (MVP)

- [ ] Transactions tab root renders hero row + categories + recent activity.
- [ ] Tapping "Scan & Pay" requests camera permission; on grant, opens camera preview; on deny, shows permission state with Settings deep-link.
- [ ] Scanning a valid UPI QR (via fixture or launch arg) shows review screen with payee + amount; biometric required; success screen on stub-succeed; audit entry written.
- [ ] Scanning invalid QR shows error; audit entry written with outcome=failed.
- [ ] "Pay to UPI ID" form validates VPA format; resolves name; biometric → success.
- [ ] "Pay to Bank" opens the existing flagship sheet; flagship XCUITest still green.
- [ ] Request money flow completes and lands on a confirmation screen.
- [ ] Bills: category grid → biller list → bill fetch → review → biometric → success; receipt audit logged.
- [ ] Bills: saved bill on bills home supports re-pay.
- [ ] Recharge: phone → operator detected → plans list → tap plan → biometric → success.
- [ ] Train: station picker works with typeahead; results list shows class availability; booking review captures passenger names; biometric → mocked PNR.
- [ ] Flight: airport picker → results → booking review → biometric → mocked reference.
- [ ] Transaction history unified across kinds; filter by date + type + account works; tap row → detail.
- [ ] Every success screen has haptic + animation + auto-dismiss (≤ 2s).
- [ ] Hide-amounts masks all amounts across Transactions UI.
- [ ] Error states render `ErrorView` with retry; never crash.
- [ ] Flagship transfer test remains green.
- [ ] QR-permission-denied UI test renders correct state.

## 11. Open questions

1. Contact picker — use real Contacts framework (adds entitlement) or fixture-only for MVP? (Default: fixture-only; real Contacts is P1.)
2. Recharge: also show data-only packs separate from Popular? (Default: separate category chip.)
3. Train booking: require Aadhaar (mocked) for verified Tatkal, or skip in MVP? (Default: skip.)
4. Should flight search support multi-city / round-trip in MVP? (Default: one-way only for MVP; RT in P1.)
5. Recent-transactions on tab root — limit 5 or 10 items? (Default: 5.)
6. Does the unified history tab show failed + pending alongside succeeded, or succeeded only? (Default: all three; status chip on each row.)
