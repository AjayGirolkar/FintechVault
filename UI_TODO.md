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

> ⚠️ **BLOCKED this session.** The `Write` tool crashes in the current VSCode-extension
> env (rejected 3×), so the new `SKILL.md` couldn't be created. `Edit` and `Bash` work fine.
> **Retry next session** via `/skill-builder`, or create the file with a Bash heredoc
> (`cat > .claude/skills/finvault-design-system/SKILL.md <<'EOF' … EOF`). The content is
> already designed: encode the real API (note code names differ from the doc —
> `FinAmountText`/`FinDeltaPill`/`FinEmptyState`, `finCardElevation()`, no `FinElevation`
> enum, no `FinRadius.xl`). Cross-reference `[[finvault-conventions]]`, don't duplicate it.

- [ ] Use `/skill-builder` (or `skill-creator`) to make `.claude/skills/finvault-design-system/`.
- [ ] Encode: the token names + when to use each, the component API, the do/don't rules, the
      "no raw Color.green/.red/.blue/.accentColor in Features" gate. Point to the design-language doc.
- [ ] Trigger description: "writing/reviewing SwiftUI UI in FinVault."

**Deliverable:** skill listed; future UI sessions apply the system without loading the full doc.

---

## S-UI-2. Signature polish & motion (✅ mostly done — commit `c8c1a0a`)
**Outcome:** the small motion details that make screenshots/video sell. All low-risk; gate every
animation behind `@Environment(\.accessibilityReduceMotion)`.

- [x] **Home net-worth hero**: counts up 0→value on first appear, tweens on reload. Done by
      swapping the hand-rolled `Text` for `FinAmountText(.hero)` (numericText baked in) driven by
      a `@State heroNetWorth`, with `countUpHero`/`tweenHero` helpers gated on Reduce Motion.
- [x] Replaced file-private `DeltaPill` → shared `FinDeltaPill` (also removed the dead struct).
- [x] **Scroll reveal** on Home section cards via a private `finScrollReveal(reduceMotion:)` helper.
      ⏳ **Wealth list rows still TODO** (only Home done this session — see leftover below).
- [x] **Haptics**: added `.success` on **payment** success (`Common/PaymentSuccessView.swift`).
      ⚠️ **Surprise:** transfer & unlock success haptics ALREADY exist in their *view models*
      (`Transfer{Confirm,OTP}ViewModel`, `UnlockViewModel` call `Haptics.success()` — a helper
      from **iOSKit**). Adding view-level haptics there would **double-fire** — left them alone.
      So the doc's `.impact(.soft)` on unlock is effectively covered (it's a `.success` today).
- [x] **Empty states** → `FinEmptyState` for holdings (`chart.pie`), goals (`target`, with
      "Create goal" action folded in), SIPs (`calendar.badge.clock`), transactions
      (`list.bullet.rectangle.portrait`). Note: legacy `EmptyStateView` is an **iOSKit** type.
- [x] Build green (FinVault scheme, iPhone 17 Pro sim). Committed `c8c1a0a`.

**Leftover for a quick follow-up:** add `finScrollReveal` to the Wealth list rows
(`Features/WealthTab/WealthRootView.swift` + `ClassHoldingsView`/`SIPsListView`/`GoalsListView`
`loaded(...)` rows). Helper currently lives `private` in `HomeTabView` — promote it to
`DesignSystem/FinComponents.swift` (or the future skill's component set) before reusing.

**Deliverable:** Home feels alive; empty states designed. Wealth-row reveal = small follow-up.

---

## S-UI-3. App icon (✅ done — commit `61858d3`)
**Outcome:** real app icon (was empty — only Contents.json).

- [x] Restrained mark: bold white **"V"** (vault) on the accent `#2E50E6→#223AB8` indigo gradient.
- [x] Rendered 1024×1024 via a **CoreGraphics + ImageIO Swift script** (`/tmp/finvault_icon.swift`,
      run with `swift <file> <appiconset-path>`) — no third-party deps, palette exact. Produced all
      3 iOS-18 variants: `icon-1024.png` (light, no-alpha), `icon-1024-dark.png` (near-black indigo
      + light-accent V, no-alpha), `icon-1024-tinted.png` (transparent + white V). Contents.json wired.
- [x] Build + validation pass (no alpha-channel error). 

> Note: the icon generator script is reproducible — re-run it to tweak the mark. Light/dark are
> App-Store-safe (no alpha). If you want a more distinctive glyph later (shield/keyhole), edit
> `drawV` in the script.

**Deliverable:** icon renders; app no longer generic. ✅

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
