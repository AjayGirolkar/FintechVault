---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Design system

> **TL;DR** — `DesignSystem/` is four files: `FinColors`, `FinTypography`, `FinSpacing`, `FinComponents`. Tokens are namespaced as `enum`s with static members so call sites read `FinSpacing.md`, `FinTypography.body()`, `FinColors.card`. Components are small SwiftUI structs (buttons, card, section header, text field, skeleton). The system is intentionally monochrome today — every `FinColors` slot resolves to `Color.primary` or a system grouped background — and there is no Dynamic Type audit, no localization, no semantic palette. P1 backlog items.

## Concept

A design system is a vocabulary the app speaks consistently:

- **Tokens** — named constants for color, typography, spacing, radius, elevation.
- **Components** — assemblies of tokens that encode interactive patterns (buttons, cards, headers).

Done well, screens become declarative arrangements of components, never raw `.font(.system(size: 14))` or `.padding(16)` literals. Done badly, the system is the same magic numbers behind a thin abstraction.

FinVault is closer to "thin abstraction" today: the structure is right (namespaced tokens, four-file layout) but the values are placeholders — see *Pitfalls* and *TODO*.

## Why it matters

- **One change point** per visual decision. Bumping the corner radius from 14 to 16 should be one edit, not 200.
- **Theming.** Light/dark adaptation, contrast modes, brand variants live behind tokens.
- **Designer ↔ engineer alignment.** Token names map 1:1 onto the design tool's variable names.
- **Snapshot stability.** Tests assert against tokens, not raw numbers.

## In FinVault

### `FinColors` — semantic color tokens

```swift
enum FinColors {
    static let background     = Color(.systemBackground)
    static let card           = Color(.secondarySystemBackground)
    static let accent         = Color.primary
    static let accentSoft     = Color.primary.opacity(0.15)
    static let textPrimary    = Color.primary
    static let textSecondary  = Color.secondary
    static let success        = Color.primary
    static let warning        = Color.primary
    static let danger         = Color.primary
}
```

(See [`FinColors.swift`](../../FinVault/FinVault/DesignSystem/FinColors.swift).) Two notes:

1. **Light/dark adaptation is automatic** because `Color(.systemBackground)` and `.primary` are dynamic colors that resolve per `colorScheme`. No manual switching.
2. **`success`, `warning`, `danger` all alias `Color.primary`** — placeholder. A real fintech design would use distinct hues with WCAG-AA contrast in both schemes. Tracked as ROADMAP P1.

### `FinTypography` — type scale

```swift
enum FinTypography {
    static func title()        -> Font { .system(size: 28, weight: .semibold, design: .rounded) }
    static func sectionTitle() -> Font { .system(size: 18, weight: .semibold, design: .rounded) }
    static func body()         -> Font { .system(size: 15, weight: .regular) }
    static func caption()      -> Font { .system(size: 12, weight: .medium) }
}
```

(See [`FinTypography.swift`](../../FinVault/FinVault/DesignSystem/FinTypography.swift).) Four roles. Static functions instead of properties because `Font` is a value the call site likes as `FinTypography.body()` for parity with future overloads (e.g. `.body(weight: .semibold)`). **Not Dynamic-Type-aware** — fixed `size:` values do not scale with the user's accessibility text size. ROADMAP P1.

### `FinSpacing` — spacing scale

```swift
enum FinSpacing {
    static let xs: CGFloat = 6
    static let sm: CGFloat = 10
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
}
```

(See [`FinSpacing.swift`](../../FinVault/FinVault/DesignSystem/FinSpacing.swift).) A 6-step ramp. Used everywhere padding/spacing appears.

### `FinComponents` — building blocks

[`FinComponents.swift`](../../FinVault/FinVault/DesignSystem/FinComponents.swift) defines:

- `FinPrimaryButton` — full-width, filled with `textPrimary` background.
- `FinSecondaryButton` — full-width, filled with `card` background.
- `FinSocialButton` — icon + label, outlined.
- `FinCard<Content: View>` — generic wrapper with rounded corners, card background, soft shadow.
- `FinSectionHeader` — header with optional trailing action button.
- `FinTextField` — single-line text field with card background.
- `FinSkeleton` — placeholder with shimmer overlay, redaction reason `.placeholder`.

Each uses tokens directly:

```swift
struct FinPrimaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(FinTypography.body())
                .foregroundColor(FinColors.background)
                .frame(maxWidth: .infinity)
                .padding(.vertical, FinSpacing.md)
                .background(FinColors.textPrimary)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}
```

Note: corner radius `14` and `18` (on `FinCard`) are **literals, not tokens**. A `FinRadius` enum is missing — small backlog item.

### How features consume the system

A typical screen body:

```swift
VStack(alignment: .leading, spacing: FinSpacing.md) {
    FinSectionHeader(title: "Accounts", actionTitle: "See all", action: { … })
    FinCard {
        VStack(alignment: .leading, spacing: FinSpacing.sm) {
            Text(account.displayName).font(FinTypography.body())
            Text(account.balance.formatted()).font(FinTypography.title())
        }
    }
    FinPrimaryButton(title: "New transfer", action: { … })
}
.padding(.horizontal, FinSpacing.md)
```

No literals. No `.font(.system(...))` calls.

## Best practices observed

- **Namespaced enum tokens** keep call sites readable (`FinSpacing.md` vs `Spacing.md`).
- **`Color(.systemBackground)` and `.primary`** for free light/dark adaptation.
- **Components own their own padding/radius defaults** so screens don't re-implement the same arrangement.
- **`@ViewBuilder` content** for the generic `FinCard<Content: View>` — works with arbitrary children.

## Pitfalls

- **Tokens that all alias `.primary`.** Looks like semantic naming but offers zero discriminator. A bug surfaced as red error text would render the same as success text today.
- **Fixed font sizes.** `FinTypography` does not honor Dynamic Type. An accessibility audit will flag this.
- **Literal corner radii inside components.** `cornerRadius: 14` and `cornerRadius: 18` are inconsistent. Add a `FinRadius` enum.
- **No spacing for "tight" or "loose" alongside the t-shirt scale.** Some screens may want `xxs` (4) or `xxl` (40). Easy to extend; do it before features start sneaking in literals.
- **`FinSkeleton` shimmer overlay is hardcoded to `Color.white`.** Visible against the dark scheme but unintentional. Should resolve from a token.

## TODO

- ROADMAP P1 — distinct semantic colors for `success` / `warning` / `danger` with WCAG-AA contrast in both schemes.
- ROADMAP P1 — Dynamic Type audit; convert `FinTypography` to use SwiftUI semantic styles (`.headline`, `.body`, …) or `Font.system(_, weight:design:)` with text-size honoring modifiers.
- Add `FinRadius` enum, replace literals.
- Add `FinElevation` (shadow tokens) — current values are inline.

## See also

- [03-environment-injection.md](./03-environment-injection.md) — `\.colorScheme` for theme-aware components.
- [01-Architecture/02-mvvm-coordinator.md](../01-Architecture/02-mvvm-coordinator.md) — views are pure functions of VM state + design system.
- ROADMAP — full design-system backlog.
