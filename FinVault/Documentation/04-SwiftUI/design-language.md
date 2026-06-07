# FinVault Design Language

> **Status:** Locked (Phase 0, 2026-06-07). This is the single source of truth for FinVault's
> visual system. Phase 1 builds these exact tokens in code; Phases 2–3 adopt them everywhere.
> Goal: **Apple-grade restraint** — clean, calm, precise, premium. Generous whitespace, one
> accent, muted semantic color, tasteful motion. Not loud, not heavily colored.

---

## 1. Design principles (the "do / don't")

**Do**
- One accent color. Use it only for *interactive* intent (primary button, links, selected
  state, the single chart line). Everything structural is ink + surface + separator.
- Let content breathe — generous margins, 8-pt rhythm, never cramped.
- Hierarchy through **type weight + size + spacing**, not color. A screen should read clearly
  in grayscale.
- Semantic color (gain/loss/warning) is **muted/desaturated** and lives **only on numbers,
  deltas, and small status dots** — never as a fill or a large block.
- Prefer system **Materials** + hairline separators over heavy drop shadows.
- Tabular (monospaced) digits for every monetary figure so columns align and numbers don't
  jitter when they animate.
- Respect Dynamic Type, Dark Mode, Reduce Motion, and VoiceOver on every component.

**Don't**
- No neon system green/red (`#34C759` / `#FF3B30`) for money — too loud for a premium feel.
- No more than **2 font weights** visible per screen.
- No gradients except the one restrained chart area-fill and the existing card gradients.
- No raw `Color.green/.red/.blue/.accentColor` or magic padding numbers in feature views —
  always go through tokens (this is the Phase 2 cleanup, currently violated in 30+ files).
- No drop shadow heavier than the single `FinElevation.card` token.

---

## 2. Color tokens

All colors are **semantic** (named by role, not hue) and ship as **asset-catalog color sets**
with explicit Light + Dark values, so appearance is designer-controlled (not computed in code).
Hex values below are the spec for the asset catalog.

### Ink (text / foreground)
| Token | Light | Dark | Use |
|---|---|---|---|
| `inkPrimary`   | `#1C1C1E` | `#F5F5F7` | Titles, primary amounts, body emphasis |
| `inkSecondary` | `#6E6E73` | `#AEAEB2` | Labels, captions, supporting text |
| `inkTertiary`  | `#AEAEB2` | `#636366` | Placeholders, disabled, faint hints |

### Surfaces
| Token | Light | Dark | Use |
|---|---|---|---|
| `surface`         | `#F2F2F7` | `#000000` | Screen background (grouped) |
| `surfaceElevated` | `#FFFFFF` | `#1C1C1E` | Cards, sheets, raised content |
| `separator`       | `#000000` @ 8% | `#FFFFFF` @ 12% | Hairlines, dividers, card borders |

> Rationale: keeps the existing iOS grouped pattern (`systemBackground` /
> `secondarySystemBackground`) but as controlled tokens — gray screen, white cards in light;
> true-black screen, charcoal cards in dark. Clean and native.

### Accent (single brand color)
| Token | Light | Dark | Use |
|---|---|---|---|
| `accent`     | `#2E50E6` | `#7C93FF` | Primary buttons, links, selected state, chart line |
| `accentSoft` | `accent` @ 12% | `accent` @ 22% | Tinted backgrounds (selected chips, icon wells) |

> A deep, slightly desaturated indigo-blue — trustworthy and calm for finance, lighter in
> dark mode for contrast. Used sparingly. (If we ever want a custom mark hue, change *only*
> this token and the whole app re-tints.)

### Semantic (muted — numbers/deltas/status only)
| Token | Light | Dark | Use |
|---|---|---|---|
| `gain`    | `#1E8E5A` | `#34B36B` | Positive delta, credit amount, up-trend |
| `loss`    | `#C0392B` | `#E5645A` | Negative delta, debit amount, down-trend |
| `warning` | `#B7791F` | `#E0A53D` | Due-soon, attention, pending |

> Deliberately desaturated vs. iOS system colors. These appear on text/dots only.

---

## 3. Typography

SF Pro (system). **`.rounded` design is reserved for monetary figures only**; all other text
uses default SF Pro. Sizes honor Dynamic Type (use relative `.font(.system(.X))` styles where
possible; the fixed sizes below are the design intent).

| Style | Spec | Use |
|---|---|---|
| `display`     | 44 / bold / **rounded** / tabular | Hero net-worth & balance figures only |
| `largeTitle`  | 34 / bold | Screen large titles |
| `title`       | 28 / semibold | Section headers, sheet titles |
| `title2`      | 22 / semibold | Card headers |
| `headline`    | 17 / semibold | List row titles, emphasis |
| `body`        | 17 / regular | Default body text |
| `subheadline` | 15 / regular | Secondary row text |
| `footnote`    | 13 / regular | Metadata, timestamps |
| `caption`     | 12 / medium | Labels, pills, tags |
| `amount`      | inherits size / **rounded / tabular** | Any `Money` rendered inline |

Rules: tabular digits (`.monospacedDigit()`) on all amounts; max 2 weights per screen;
line-height default; never letter-spacing tweaks.

---

## 4. Spacing (8-pt grid)

Migrate `FinSpacing` to a strict 8-pt rhythm (current values 6/10/16/24/32 are off-grid):

| Token | Value | Use |
|---|---|---|
| `xxs` | 4  | Icon-to-label, tight inner gaps |
| `xs`  | 8  | Within a row |
| `sm`  | 12 | Between related elements |
| `md`  | 16 | Default padding, screen H-margins |
| `lg`  | 24 | Between cards / sections |
| `xl`  | 32 | Major section breaks |
| `xxl` | 48 | Hero / empty-state breathing room |

Screen horizontal margin = `md` (16). Inter-card spacing = `lg` (24). Card inner padding = `md`.

---

## 5. Shape & elevation

| Token | Value |
|---|---|
| `FinRadius.sm` | 10 (chips, small controls) |
| `FinRadius.md` | 14 (buttons, fields) |
| `FinRadius.lg` | 20 (cards, sheets) — `.continuous` |
| `FinElevation.card` | shadow `inkPrimary`@6% • radius 12 • y 6 (light); in dark use `surfaceElevated` + `separator` hairline instead of shadow |

Cards = `surfaceElevated` + `FinRadius.lg` + 1px `separator` border + `FinElevation.card`.
Prefer `.regularMaterial` / `.ultraThinMaterial` for overlays, nav/tab backgrounds, sheets.

---

## 6. Motion

| Pattern | Spec |
|---|---|
| Default transition | `.spring(response: 0.35, dampingFraction: 0.85)` |
| Number changes | `.contentTransition(.numericText())` + animate value (net worth, balances, deltas) |
| Scroll reveal | `.scrollTransition`: opacity 0.6→1, scale 0.97→1 on cards/list rows |
| Sheet / push | system default (don't override) |
| Hero count-up | animate amount from 0 → value on first appear (Home net worth) |

Haptics: `.success` on Transfer/payment success; `.impact(.soft)` on biometric unlock;
`.selection` on toggles/segment changes. **Always gate motion behind `accessibilityReduceMotion`.**

---

## 7. Component API (built in Phase 1)

These consume the tokens above; feature views consume these (not raw SwiftUI styling):

- `AmountText(_ money: Money, style: .default | .delta | .hero, masked: Bool)` — `en_IN`
  formatting, `.rounded` + tabular, applies `gain`/`loss` for `.delta`, honors the existing
  `preferences.hideAmounts` masking.
- `DeltaPill(delta:percent:masked:)` — muted gain/loss, arrow glyph, % — unify the ad-hoc one
  currently inline in `HomeTabView`.
- `FinCard { ... }` — upgraded: `surfaceElevated` + `FinRadius.lg` + hairline + `card` elevation.
- `FinPrimaryButton` / `FinSecondaryButton` — `accent` / tinted, `FinRadius.md`, pressed state.
- `EmptyStateView(icon:title:message:action:)` — designed empty state (for entry-state persona).
- `LoadingView` / `ErrorView` — consolidate the existing feature-level look into one style.
- `SectionHeader(title:action:)` — unify `FinSectionHeader` + `Features/Common/SectionHeader`.
- `chartStyle()` modifier — shared axis/gridline/foreground styling so every Swift Chart matches
  (1pt `accent` line, faint `separator` gridlines, hidden noise, area fill `accent`@8%→0%).

Every component ships a light **and** dark `#Preview` — these are the README screenshot source.

---

## 8. Reference inspiration (the bar we're matching)

- Apple **HIG** — Color / Typography / Materials / Layout / Motion.
- Apple **Card / Wallet** — grayscale-forward, one-accent discipline, large-number hierarchy.
- **Copilot Money**, **Mercury**, **Monzo (light)** — restrained fintech spacing & muted semantics.
- Apple **Swift Charts** (WWDC "Hello Swift Charts") — calm financial chart styling.

---

## 9. Adoption gate (definition of done for the visual upgrade)

1. Every token above exists in code + asset catalog (Phase 1).
2. `grep -rn "Color.green\|Color.red\|Color.blue\|accentColor" FinVault/FinVault/Features` → ~0.
3. Home, Wealth, Transfer render correctly in **light + dark**, Dynamic Type XL, Reduce Motion.
4. Component previews render in both appearances and become the README/case-study screenshots.
