---
doc: 02-ux-design-system
status: draft
owner: design
last-updated: 2026-04-20
---

# 02 — UX & Design System

> **Review checkpoint**: before any tab moves into implementation, the user must review the UX references section per tab (and paste/confirm Dribbble / Behance URLs). This doc stays as-is; URLs land in each `tabs/*.md` file.

## Design principles

1. **Quiet over loud.** Banking-grade calm; no marketing gradients; no emoji in UI copy.
2. **Density with breathing room.** Match INDmoney / CRED density, not Paytm's explosion.
3. **Every screen answers one question.** The hero above the fold tells the user what they came for.
4. **Safe actions dominate.** Destructive/financial CTAs are last, not biggest.
5. **States before pixels.** Every screen has loading / empty / error / offline / permission-denied state; designed before the happy path.
6. **Accessibility is a constraint, not a feature.** Dynamic Type, VoiceOver labels, 4.5:1 contrast minimum — no exceptions.
7. **iOS-native first.** SF Symbols, native pickers, `.sheet`, `.navigationTitle` — resist custom chrome until necessary.

## Colour tokens

Defined in `Assets.xcassets/Colors/` (new) as colour sets with Any/Dark appearance. Values are directional; designer may tune.

| Token | Light | Dark | Use |
|---|---|---|---|
| `accent.primary` | `#1E5FFF` | `#4B8CFF` | Primary CTA, selection, active tab tint |
| `accent.secondary` | `#6C5CE7` | `#A692FF` | Wealth tab, highlights |
| `surface.base` | `#F7F8FB` | `#0C0F14` | App background |
| `surface.card` | `#FFFFFF` | `#161B22` | Cards, modals |
| `surface.elevated` | `#FFFFFF` | `#1E242D` | Popovers, menus |
| `text.primary` | `#0A0F1C` | `#F0F3F8` | Body text |
| `text.secondary` | `#4A5568` | `#A0AEC0` | Supporting text |
| `text.tertiary` | `#8B95A6` | `#6E7A8A` | Meta, timestamps |
| `success` | `#12A36B` | `#3CD28E` | Credits, success states, portfolio gain |
| `warning` | `#E0A100` | `#FFC840` | Due-soon, attention |
| `danger` | `#D83A44` | `#FF6B74` | Errors, debits, portfolio loss |
| `divider` | `#E6E9EF` | `#202731` | Hairlines, borders |

Existing `AccentColor.colorset` stays as a pointer that resolves to `accent.primary`.

## Typography ramp

Use SF Pro via SwiftUI's system font. Dynamic Type supported on every screen.

| Role | Style | Weight | Example |
|---|---|---|---|
| Display | `.largeTitle` | `.bold` | Net-worth hero number |
| Title L | `.title` | `.semibold` | Tab-root screen title |
| Title M | `.title2` | `.semibold` | Section header |
| Title S | `.title3` | `.medium` | Card title |
| Body | `.body` | `.regular` | Primary body text |
| Body emphasis | `.body` | `.semibold` | Amounts inline |
| Callout | `.callout` | `.regular` | Supporting copy |
| Footnote | `.footnote` | `.regular` | Meta, timestamps |
| Caption | `.caption` | `.regular` | Disclaimers, labels |
| Mono amount | `.body` monospaced digits | `.semibold` | Any tabular amount |

**Rule:** amounts always use `.monospacedDigit()` so numbers line up in lists.

## Spacing & layout tokens

| Token | Value | Use |
|---|---|---|
| `s-1` | 4 | Icon-to-label gap |
| `s-2` | 8 | Tight pairs |
| `s-3` | 12 | Field row internal |
| `s-4` | 16 | Default component padding |
| `s-5` | 24 | Section gap |
| `s-6` | 32 | Hero-to-content gap |
| `s-7` | 48 | Screen-top breathing |

| Radius | Value | Use |
|---|---|---|
| `r-s` | 8 | Chips, tags |
| `r-m` | 14 | Buttons, fields |
| `r-l` | 20 | Cards |
| `r-xl` | 28 | Hero cards, modals |

| Elevation | Shadow | Use |
|---|---|---|
| `e-0` | none | Base |
| `e-1` | `y:1 blur:4 alpha:.05` | Cards |
| `e-2` | `y:4 blur:14 alpha:.08` | Elevated cards, sheets |
| `e-3` | `y:10 blur:28 alpha:.12` | Pickers, popovers |

## Iconography

- **SF Symbols first** — use `Label(_, systemImage:)` everywhere possible.
- Consistent set per concept: `house.fill` (home), `chart.line.uptrend.xyaxis` (wealth), `arrow.left.arrow.right.circle.fill` (payments), `creditcard.fill` (accounts), `person.crop.circle.fill` (profile), `qrcode.viewfinder` (QR), `bolt.fill` (electricity), `phone.fill` (recharge), `tram.fill` (train), `airplane` (flight), `building.columns.fill` (bank), `shield.lefthalf.filled` (security).
- **Custom only when**: brand card visuals (credit card gradient), asset-class badges (EPF, NPS), biller logos (stored as PDF/SVG in assets if provided; placeholder monogram otherwise).
- Weight: default `.regular`; use `.fill` variant for selected/emphasised states.

## Components (reused & new)

### Existing — keep using
- [LoadingView.swift](../FinVault/FinVault/Presentation/Common/LoadingView.swift) — skeleton/progress
- [ErrorView.swift](../FinVault/FinVault/Presentation/Common/ErrorView.swift) — error with retry
- [EmptyStateView.swift](../FinVault/FinVault/Presentation/Common/EmptyStateView.swift) — empty placeholder
- [SectionHeader.swift](../FinVault/FinVault/Presentation/Common/SectionHeader.swift) — reusable section label
- [Haptics.swift](../FinVault/FinVault/Shared/Haptics.swift) — tap / success / warning / error

### New shared components (to be added alongside tab implementations)

| Component | Purpose | Lives in |
|---|---|---|
| `AmountLabel(_ money:, style:)` | Renders `Money` with mono digits + colour by sign | `Presentation/Common/` |
| `PillTag(_ text:, tone:)` | Compact rounded chip (Due / Paid / Pending / Failed) | `Presentation/Common/` |
| `ActionTile(icon:, title:, action:)` | Square/rounded tile for quick-actions grid | `Presentation/Common/` |
| `CardVisual(card:)` | CRED-style gradient card face (masked PAN, name, network) | `Presentation/Common/` |
| `AssetClassCard(summary:)` | Wealth-tab asset class row (name, value, delta, spark) | `Presentation/Common/` |
| `QRScannerOverlay()` | Reticle + torch button + cancel | `Presentation/TransactionsTab/QR/` |
| `ProgressRing(progress:)` | Goal progress + SIP progress | `Presentation/Common/` |

Each follows the existing View + `@Bindable ViewModel` template in [finvault-conventions](../.claude/skills/finvault-conventions/SKILL.md).

## State conventions (applied to every screen)

Every `ViewModel.State` enum has these cases at minimum:

```swift
enum State {
    case loading
    case empty
    case loaded(Data)
    case error(VaultError)
}
```

Specific screens may add `.offline`, `.permissionDenied`, `.lockout`, `.degradedAttestation` as needed. Each state renders a real view:

| State | Render |
|---|---|
| `.loading` | `LoadingView` (skeleton preferred over spinner where layout is knowable) |
| `.empty` | `EmptyStateView` with illustration + primary CTA |
| `.loaded` | Happy-path content |
| `.error(e)` | `ErrorView` with `e.userMessage` + retry |
| `.offline` | `ErrorView` variant with offline copy |
| `.permissionDenied` | Explanation + "Open Settings" deep link |
| `.lockout` | Countdown timer + "Try again in X seconds" |
| `.degradedAttestation` | Banner (non-blocking for demo flows; blocking for real-money stretch) |

## Haptics matrix

Applied via `Haptics.*`:

| Event | Haptic |
|---|---|
| Primary CTA press | `Haptics.tap()` |
| Selection change (picker, tab) | `Haptics.selection()` |
| Validation error inline | `Haptics.warning()` |
| Payment / transfer success | `Haptics.success()` |
| Payment / transfer failure | `Haptics.error()` |
| QR recognised | `Haptics.success()` |
| Biometric prompt shown | none (OS handles) |

Existing `Haptics.swift` already covers the first four; add `.selection()` if missing.

## Accessibility rules

1. Every interactive element has a VoiceOver label that states **purpose**, not just visual content (e.g. `"Pay by scanning QR code"`, not `"QR icon"`).
2. Amounts are read as `"Twelve thousand four hundred rupees"` via `AmountLabel` accessibility value (uses `Money.formatted()` long form).
3. Colour is never the only signal: success/danger also have icon + position/label.
4. Minimum tap target: 44×44pt.
5. Reduce Motion respected on animations (success celebration, chart scrubbing, tab transition).
6. Reduce Transparency respected on glassy surfaces.
7. Dynamic Type supported up to `accessibility3`; hero numbers clamp below that point using `.lineLimit(1).minimumScaleFactor(0.6)`.

## Copy & tone

- **No exclamation marks.** "Payment successful" not "Payment successful!".
- **Use ₹ symbol** with Indian grouping: `₹1,23,456` (not `₹123,456`).
- **Dates**: `"20 Apr 2026"` in lists; `"20 April 2026, 3:42 PM"` in details.
- **Error copy**: describe what happened + what to do. Never raw technical reason in user text (that goes to Logger at `privacy: .private`).
- **Loading copy**: one noun (`"Loading portfolio…"`), not a sentence.
- **Empty copy**: one-line what + one-line why ("No saved payees · Pay someone once and we'll save them here.").
- **Sensitive copy**: card PAN as `•••• 4821`; UPI ID masked as `r••••@okhdfcbank` in list contexts, full in detail contexts.

## Formatting helpers

Add a lightweight Indian-number formatter to `Shared/Money.swift` (existing file). Example:

```swift
extension Money {
    func formatted(style: Style = .compact) -> String
    func accessibilityReadout() -> String   // "Twelve thousand four hundred rupees"
}

enum Style { case compact, full, masked }
```

No new dependencies; uses `NumberFormatter(locale: Locale(identifier: "en_IN"))`.

## UX reference strategy (per tab)

Each `tabs/*.md` has its own **UX references** section. The template is:

```markdown
## 4. UX references

> Review and confirm URLs before implementation.

| # | App / Shot | What to borrow | URL |
|---|---|---|---|
| 1 | <App name>, <screen> | <one-line note on what we want to mimic> | _(user to confirm)_ |
| 2 | <Dribbble shot name> | <one-line note> | _(user to confirm)_ |
| 3 | <Behance project> | <one-line note> | _(user to confirm)_ |

**Pattern notes**: what we are NOT borrowing, what makes FinVault's version different.
```

**Why blank URLs:** per policy I cannot invent URLs. I describe the visual pattern precisely enough that the user (or designer) can search Dribbble / Behance for it and drop the link in. Once confirmed, we translate the pattern into SwiftUI layout specs.

## Suggested Dribbble / Behance search queries (starting points)

The user can use these as seed queries — links go into individual tab docs.

| Tab | Search terms |
|---|---|
| Home | `dribbble paytm home redesign`, `phonepe home concept`, `fintech home quick actions ios`, `cred garage home` |
| Wealth | `indmoney dashboard redesign`, `portfolio tracker app ios`, `wealth dashboard dark mode`, `mutual fund holdings ui` |
| Transactions (QR) | `phonepe scanner concept`, `gpay scan pay ui`, `qr scanner overlay fintech`, `payment confirmation screen` |
| Transactions (bills) | `bill payment app ui`, `paytm bills redesign`, `utility bill category grid ios` |
| Travel | `irctc redesign dribbble`, `flight search app ios`, `train booking app minimal` |
| Accounts | `cred cards ui`, `credit card list app dark`, `fi money accounts ios`, `jupiter balance screen` |
| Profile | `ios settings redesign fintech`, `kyc status card ui`, `profile screen minimalist banking` |

## Design deliverables (before each tab's Phase)

Before entering a tab's implementation phase, ensure:

- [ ] UX references section in that tab's doc has URLs confirmed by user
- [ ] Wireframes in that tab's doc (ASCII fine) match the user's mental model
- [ ] Any new shared components identified are listed here (this doc)
- [ ] Any new colours / icons are added to Assets before the first PR

## Open questions

1. Dark mode as first-class or follow-up polish? (Default: first-class — colour tokens already dual-valued.)
2. Custom app icon variants per tier (e.g. gold for premium users)? (Default: out of scope.)
3. Hero illustrations: SF Symbols only, or commission a small illustration set for empty states? (Default: SF Symbols only in MVP; stretch for illustrations.)
