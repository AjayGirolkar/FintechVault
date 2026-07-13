---
title: Accessibility & Localization — Quality Bar
companion: INTERVIEW-PREP-iOS-Architecture.md
status: active
last-updated: 2026-06-21
---

# Accessibility & Localization — the architect's quality bar

> Often the question that separates "ships features" from "owns the product." FinVault has gaps: one lone `accessibilityIdentifier` on `RootTabView` (ROADMAP #12), no `Localizable.strings` (#14), `FinTypography` uses fixed sizes that ignore Dynamic Type (#33). Knowing the *strategy* to close these is the architect signal.

## Part A — Accessibility (a11y)

### A.1 The four pillars

| Pillar | API | FinVault hook |
|--------|-----|---------------|
| **VoiceOver** | `.accessibilityLabel/Value/Hint/Traits` | a balance card must read "Savings, 12,340 rupees", not "12340" |
| **Dynamic Type** | text styles / `@ScaledMetric` | `FinTypography` must scale (currently fixed `size:` — #33) |
| **Contrast / color** | semantic colors, WCAG AA | `FinColors.success/.warning` all alias `Color.primary` today (#32) — fails contrast + colorblind |
| **Motion / interaction** | `.accessibilityReduceMotion`, 44pt targets | gate `finScrollReveal` animation on reduce-motion |

### A.2 VoiceOver done right (money is the hard case)

```swift
FinAmountText(account.balance)
    .accessibilityElement(children: .ignore)            // merge label+amount into one node
    .accessibilityLabel(account.name)
    .accessibilityValue(account.balance.accessibilityString)  // "12,340 rupees", spelled for VO
    .accessibilityHint("Double-tap to view transactions")
```

- **Combine related nodes** — a card = one accessibility element, not 4 separate reads. `.accessibilityElement(children: .combine/.ignore)`.
- **Money must be spoken, not spelled** — `123` should read "one hundred twenty-three", currency too. Use a `NumberFormatter`-backed accessibility string, never the raw glyph (VO reads "₹" badly).
- **Traits** — `.isButton`, `.isHeader`, `.updatesFrequently` (a live balance), `.isSelected` (tab).
- **Hide decoration** — `.accessibilityHidden(true)` on purely visual chrome so VO doesn't read noise.

### A.3 Dynamic Type — the FinTypography fix

```swift
// WRONG (current): ignores user's text-size setting
static let title = Font.system(size: 22, weight: .bold)
// RIGHT: scales with accessibility text sizes
static let title = Font.system(.title2, weight: .bold)          // text-style API
// or for custom fonts:
@ScaledMetric(relativeTo: .body) var rowHeight = 44
```

- Map every token to a **text style** (`.body`, `.title2`, `.caption`) so it honors the user's setting up to accessibility XXXL.
- **Test at the extreme** — Accessibility Inspector → bump to AX5; layouts must reflow (use `ViewThatFits`/wrapping, not truncation) and not clip the balance.
- **`@ScaledMetric`** for spacing/sizes that must grow with text.

### A.4 Accessibility identifiers (the testing tie-in)

- `accessibilityIdentifier` ≠ `accessibilityLabel` — **identifier** is the stable hook for UI tests (invisible to VO); **label** is what VO speaks. FinVault needs a **per-screen identifier strategy** (#12) so UI tests (#10: unlock, transfer, logout) can address elements reliably.
- Architect move: a small `A11yID` enum namespacing identifiers, applied in a `.finAccessID(.transferConfirmButton)` modifier — consistent, refactor-safe, lint-checkable.

## Part B — Localization (l10n) + Internationalization (i18n)

### B.1 The infra FinVault is missing

```swift
// Hardcoded today -> wrap with String Catalog (.xcstrings, modern) or Localizable.strings
Text("Send money")                 // becomes:
Text("transfer.send.title")        // key
// VaultError already separates user/technical — pipe userMessage through localization (#31)
var userMessage: String { String(localized: "error.biometric.lockedOut") }
```

- **String Catalog (`.xcstrings`)** is the 2026 default — typed keys, pluralization, per-language coverage UI, auto-extracts from `Text`/`String(localized:)`.
- **`VaultError.userMessage` is the priority** (#31) — currently hardcoded English; key it off case names so a French user sees a French error. *technicalReason stays English (it's for logs).*

### B.2 i18n traps a fintech must get right

- **Currency & number formatting** — `Decimal` + `FormatStyle`/`NumberFormatter` with the user's `Locale`; "1,234.56" (US) vs "1.234,56" (DE) vs "12,34,567" (IN lakh grouping). *Never string-concatenate "₹" + amount.* FinVault's `Money` value type is the right anchor.
- **Dates / time zones** — `Date.FormatStyle` localized; store UTC, display local. (Your PostgREST `timestamptz` parsing already respects this server-side.)
- **Pluralization** — "1 transaction" vs "2 transactions" via String Catalog plural variants, not `if count == 1`.
- **RTL (Arabic/Hebrew)** — use **leading/trailing**, never left/right; `.environment(\.layoutDirection, .rightToLeft)` to test; SF Symbols mirror automatically, custom chevrons need `.flipsForRightToLeftLayoutDirection`.
- **Text expansion** — German runs ~35% longer; don't fix button widths. Same constraint as Dynamic Type — reflow, don't truncate.

### B.3 Strategy (how an architect rolls it out)

1. **Stop the bleed** — lint rule banning raw `Text("literal")` in Features (like the design-token gate).
2. **Migrate to String Catalog** — extract existing strings, key by `screen.element`.
3. **Pseudo-localization** in CI — auto-expand + accent strings to catch clipping/hardcoded text before a translator is hired.
4. **Localize errors first** (`VaultError`), then user-facing flows, then marketing copy.

## Rapid-fire Q&A

- **Q: How does a VoiceOver user hear a balance card?** One combined element: label = account name, value = amount spoken as words + currency (formatter-backed, not the raw glyph), hint = action. Decoration hidden.
- **Q: accessibilityLabel vs accessibilityIdentifier?** Label = spoken by VO; identifier = invisible stable hook for UI tests. Different jobs.
- **Q: Make custom fonts honor Dynamic Type?** Map tokens to text styles (`.title2`) or `@ScaledMetric relativeTo:`; test at AX5; reflow layouts with `ViewThatFits`.
- **Q: How do you format money across locales?** `Decimal` + locale-aware `FormatStyle`/`NumberFormatter`; never concatenate symbol + number; respect grouping (lakh vs thousand) and RTL.
- **Q: RTL — what breaks?** Hardcoded left/right, non-mirroring custom glyphs, fixed widths. Fix: leading/trailing, `flipsForRightToLeftLayoutDirection`, reflowing layouts.
- **Q: Roll out l10n on a mature app — first step?** Lint-ban raw string literals to stop new drift, migrate to String Catalog, localize `VaultError` user messages first, pseudo-loc in CI.

**What the interviewer tests:** do you treat a11y/l10n as a *system* with lint gates + token strategy + CI checks (not per-screen afterthoughts), and do you know the money/RTL/Dynamic-Type traps that bite a global fintech.
