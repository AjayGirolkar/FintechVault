# FinVault — UI/UX + Showcase TODO

> **Context for any session opening this file:**
> Goal: make FinVault look exceptional with **Apple-grade restraint** (clean, calm, one accent,
> muted semantics, tasteful motion — not loud), then package it as a portfolio/case-study piece
> to win freelance clients. App Store launch deferred until a strong use case is proven.
>
> **Design language is locked** — read `FinVault/Documentation/04-SwiftUI/design-language.md`
> before any UI work. **Design system is built + adopted** (commit `style(ui): adopt
> Apple-restraint design system`, branch `ui/design-system-adoption`).
>
> **Token-saving rule per session:** load only this file + the design-language doc + the one
> folder you're touching. Don't re-explore the repo.

---

## ✅ Done (Phases 0–2)

- **Tokens** (`DesignSystem/`): `FinColors` (semantic + legacy aliases, 9 light+dark asset color
  sets `FinInkPrimary/…/FinAccent/FinGain/FinLoss/FinWarning`), `FinTypography` (full scale +
  `amount()`), `FinSpacing` (8-pt) + `FinRadius`, `FinComponents` (material `FinCard`,
  `FinAmountText`, `FinDeltaPill`, `FinEmptyState`, `finChartStyle()`, `finCardElevation()`,
  upgraded buttons/fields, light+dark `#Preview`s).
- **Adoption**: ~173 color-token swaps across ~47 views; global `.tint(FinColors.accent)` at
  `App/FinVaultApp.swift`. Build green (FinVault scheme, Debug, iPhone 17 Pro sim).
- **Intentional leftovers** (do NOT "fix"): categorical settings-icon colors (`.blue/.purple/
  .teal/.yellow/.indigo`), Mastercard logo circles, `.tint(.orange)` swipe actions.

---

## S-UI-1. Token API skill (do first — saves tokens every later session)
**Outcome:** a `finvault-design-system` skill so future UI work doesn't re-read the doc.

- [ ] Use `/skill-builder` (or `skill-creator`) to make `.claude/skills/finvault-design-system/`.
- [ ] Encode: the token names + when to use each, the component API, the do/don't rules, the
      "no raw Color.green/.red/.blue/.accentColor in Features" gate. Point to the design-language doc.
- [ ] Trigger description: "writing/reviewing SwiftUI UI in FinVault."

**Deliverable:** skill listed; future UI sessions apply the system without loading the full doc.

---

## S-UI-2. Signature polish & motion (1 session — the screenshot "wow")
**Outcome:** the small motion details that make screenshots/video sell. All low-risk; gate every
animation behind `@Environment(\.accessibilityReduceMotion)`.

- [ ] **Home net-worth hero** (`Features/HomeTab/HomeTabView.swift`): animate the figure count-up
      on first appear; `.contentTransition(.numericText())` on the amount so reloads tween.
- [ ] Replace the file-private `DeltaPill` in HomeTabView with the shared `FinDeltaPill`.
- [ ] **Scroll reveal**: `.scrollTransition { c, p in c.opacity(...).scaleEffect(...) }` (opacity
      0.6→1, scale 0.97→1) on Home section cards + Wealth list rows.
- [ ] **Haptics**: `.success` on Transfer success (`Features/Transfer/TransferSuccessView.swift`)
      and payment success; `.impact(.soft)` on biometric unlock (`Features/Unlock/UnlockView.swift`).
      Use `UINotificationFeedbackGenerator` / `UIImpactFeedbackGenerator` (or `.sensoryFeedback`).
- [ ] **Empty states**: swap the entry-state persona's "no data" views to `FinEmptyState`
      (Wealth holdings/SIPs/goals empty; Transactions empty). Test as **Ashish** persona.
- [ ] Build after each (FinVault scheme, iPhone 17 Pro sim). Commit `style(ui): signature motion`.

**Deliverable:** Home + Wealth feel alive; empty states designed.

---

## S-UI-3. App icon (1 short session — blocks every screenshot/TestFlight)
**Outcome:** real app icon (`Assets.xcassets/AppIcon.appiconset` is empty — only Contents.json).

- [ ] Design a restrained mark matching the palette (accent `#2E50E6` on light/ink ground;
      e.g. a vault/shield/"V" glyph — simple, Apple-clean, legible at small size).
- [ ] Produce 1024×1024 + required sizes (use an icon generator or a single 1024 with the
      single-size appiconset format). Drop into the appiconset, update Contents.json.
- [ ] Build + verify icon shows on the sim home screen.

**Deliverable:** icon renders; app no longer generic.

---

## S-UI-4. Screenshot + demo capture (1 session — needs a logged-in session)
**Outcome:** the visual assets for the README/case study.

- [ ] Run app in sim, log in as **Ajay** (`ajay.test@finvault.app` / `Password123!`) — rich data —
      and **Ashish** — empty state. (Automated headless login isn't feasible; drive the sim UI.)
- [ ] Capture key screens light **and** dark: Home, Wealth (+ AI analysis), Accounts/Card,
      Transfer flow, Transactions, Profile. `xcrun simctl io <udid> screenshot`.
- [ ] Frame the shots (clean device frames) into `marketing/` (gitignored or committed — decide).
- [ ] **Demo GIF/video** 20–30s: unlock → Home → Wealth + AI → Transfer success.
- [ ] Note: `App/FinVaultApp.swift` uses `.preferredColorScheme(preferences.theme.colorScheme)` —
      set theme to system (or toggle in-app Settings → Appearance) so dark-mode shots actually flip.

**Deliverable:** light+dark screenshots of every key screen + one demo clip.

---

## S-UI-5. README + case study (1–2 sessions — the client-winning deliverable)
**Outcome:** repo reads like a flagship in 60 seconds.

- [ ] **README.md** (repo root, none today): one-line pitch, hero screenshot, demo GIF, feature
      list, **architecture diagram** (MVVM + Coordinator + Clean + Supabase), security highlights
      (Keychain ACL / CryptoKit / cert pinning / App Attest), tech stack, design-system summary,
      local-run steps, the 5 personas table.
- [ ] **Case study** (`Documentation/00-Overview/case-study.md`): problem → architecture decisions
      → design-system story (token system enforced across a 290-file app) → security → AI → outcome.
- [ ] **LinkedIn post** via `/linkedin-post` (check `AboutMe.md` voice): "Senior iOS dev shipping
      with AI agents" angle.
- [ ] **Retire stale docs**: `Roadmap.md` + `Progress.md` describe the pre-Supabase state — update
      or delete so a reviewer isn't misled.

**Deliverable:** README renders on GitHub with hero + GIF + diagram.

---

## S-UI-6. Code-quality signals (1 session — backs the "senior" claim)
**Outcome:** tests beyond the current Security + Money only.

- [ ] ViewModel unit tests for 3–4 representative VMs (Home, Wealth, Transfer) using the existing
      Mock repositories (`Data/.../Mock*`). Fast, deterministic.
- [ ] Note coverage + testing approach in the README.

**Deliverable:** green test target with VM coverage; README mentions it.

---

## Deferred — App Store launch (only when a standout use case is proven)
Pick 1–2 standout features, build, THEN submit. See `BACKEND_TODO.md` S9–S12 for the compliance
checklist (privacy manifest, visible account deletion, push, prod cert pinning + App Attest,
observability, submission). Needs Apple Developer account ($99/yr) + Anthropic API credits
(current `ai-analyze` returns 502 — account out of credits).

**Standout feature shortlist (most differentiated first):**
- AI spending intelligence (monthly insights, large-spend/anomaly alerts, "where did my money go")
  — leverages existing `ai-analyze` Edge Function. Needs Anthropic credit top-up.
- Goal-based planning w/ projections + nudges (goals infra exists).
- Subscription/mandate radar (detect recurring debits).
- Multi-currency (schema already multi-currency) or shared/family view.

---

## Per-session rules (token discipline)
1. One S-UI-N (or sub-batch) per session. Don't bundle.
2. Load only: this file + design-language doc + the target folder.
3. End each session: mark `[x]`, add a 2–3 line note of anything surprising, commit with a
   conventional message, leave a clear next-session pointer.
4. Build after each change set (FinVault scheme, Debug, iPhone 17 Pro sim) before committing.
