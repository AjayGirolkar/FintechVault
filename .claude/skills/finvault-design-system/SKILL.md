---
name: finvault-design-system
description: Load whenever writing or reviewing SwiftUI UI in the FinVault project. Encodes the real design-token + component API (FinColors, FinTypography, FinSpacing/FinRadius, FinCard, FinAmountText, FinDeltaPill, FinEmptyState, buttons, finScrollReveal) and the "no raw colors/fonts in Features" gate so UI work doesn't re-read the design-language doc each turn. Pairs with finvault-conventions (architecture); this one is visual layer only.
---

# FinVault Design System

Apple-grade restraint: clean, calm, ONE accent (indigo), muted semantics, tasteful motion.
All tokens live in `FinVault/FinVault/DesignSystem/`. This skill = the API; the full rationale
is in `FinVault/Documentation/04-SwiftUI/design-language.md` (only open it if redesigning tokens).
Architecture/MVVM rules live in [[finvault-conventions]] — don't duplicate them here.

## The gate (enforce on every UI review)

In `Features/**`, NO raw `Color.green/.red/.blue/.accentColor`, no raw `.font(.system(...))`,
no magic-number padding/cornerRadius. Use tokens. `.tint(FinColors.accent)` is set globally in
`App/FinVaultApp.swift` — don't re-set per view.

**Intentional exceptions (do NOT "fix"):** categorical settings-icon colors
(`.blue/.purple/.teal/.yellow/.indigo`), Mastercard logo circles, `.tint(.orange)` swipe actions.

## Colors — `FinColors` (asset-backed, light+dark)

| Token | Use |
|-------|-----|
| `inkPrimary` / `inkSecondary` / `inkTertiary` | text hierarchy |
| `surface` | screen background (grouped) |
| `surfaceElevated` | cards, sheets, raised content |
| `separator` | hairlines, dividers, card borders |
| `accent` / `accentSoft` | the one accent; `accentSoft` = 12% fill for icon chips |
| `gain` / `loss` / `warning` | semantics — money up / down / caution |
| `finSemantic(negative:)` | pick gain/loss by sign — use for deltas |

Legacy aliases exist (`background`, `card`, `textPrimary`, `textSecondary`, `success`, `danger`)
— prefer the canonical names above in new code.

## Typography — `FinTypography` (functions, not constants)

`display()` 44 rounded · `largeTitle()` 34 · `title()` 28 · `title2()` 22 · `headline()` 17 ·
`body()` 17 · `subheadline()` 15 · `footnote()` 13 · `caption()` 12 · `sectionTitle()` 18.
Numbers: `amount(_ size: CGFloat = 17, weight: .semibold)` — monospaced-digit money font.
Call as `.font(FinTypography.title())`.

## Spacing & radius (8-pt)

`FinSpacing`: `xxs 4 · xs 8 · sm 12 · md 16 · lg 24 · xl 32 · xxl 48`.
`FinRadius`: `sm 10` (chips/small controls) · `md 14` (buttons/fields) · `lg 20` (cards/sheets,
use `.continuous`). NOTE: there is **no `FinRadius.xl`** and **no `FinElevation` enum** — don't
invent them.

## Components — `FinComponents.swift`

- `FinCard(padding: CGFloat = FinSpacing.md) { content }` — material card + `finCardElevation()`.
- `FinSectionHeader(title:, actionTitle: String? = nil, action: (() -> Void)? = nil)`.
- `FinAmountText(money: Money, style: .primary | .hero | .delta, masked: Bool = false)` — bakes in
  `numericText` transition (count-up/tween) + en_IN formatting. `.hero` = display size.
- `FinDeltaPill(delta: Money, percent: Double, masked: Bool = false)` — auto gain/loss tint.
- `FinEmptyState(icon:, title:, message:, actionTitle: String? = nil, action: (() -> Void)? = nil)`.
- `FinTextField(title:, text: Binding<String>)`.
- `FinSkeleton()` — shimmer placeholder.
- Buttons: `FinPrimaryButton(title:, action:)`, `FinSecondaryButton(title:, action:)`,
  `FinSocialButton(title:, systemImage:, action:)`.

## View modifiers (`extension View` in FinComponents)

- `.finCardElevation()` — soft shadow (dark mode = no shadow). `FinCard` already applies it.
- `.finChartStyle()` — Swift Charts sparkline look (axes hidden, transparent plot).
- `.finScrollReveal(reduceMotion: Bool)` — calm fade/scale-in as content enters viewport. No-op
  when Reduce Motion on. Works on ScrollView children AND List rows.

## Motion rules

- Gate EVERY animation behind `@Environment(\.accessibilityReduceMotion) private var reduceMotion`.
- `FinAmountText` count-up: drive a `@State` Money, animate on appear/reload, gate on reduceMotion.
- Haptics come from iOSKit's `Haptics` helper. CHECK the view model first — transfer/OTP/unlock
  VMs already call `Haptics.success()`; adding view-level haptics there double-fires.

## Do / Don't

- DO mirror the existing `loaded(_:)` section pattern; apply `.finScrollReveal` per section/row.
- DO build before commit: FinVault scheme, Debug, iPhone 17 Pro sim.
- DON'T add third-party deps. DON'T hardcode hex/fonts in Features. DON'T re-tint per view.
- DON'T open design-language.md for routine UI — this skill is the operating API.
