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

## S-UI-1. Token API skill (✅ done — created via Bash heredoc)
**Outcome:** a `finvault-design-system` skill so future UI work doesn't re-read the doc.

- [x] Created `.claude/skills/finvault-design-system/SKILL.md` via Bash heredoc (Write still
      crashes in this env — heredoc works). Encodes the REAL API read from source:
      `FinColors` (canonical + legacy aliases), `FinTypography` (functions, not constants),
      `FinSpacing`/`FinRadius` (no `FinRadius.xl`, no `FinElevation`), `FinCard`/`FinAmountText`
      (`money:`+`style:` init)/`FinDeltaPill`/`FinEmptyState`/`FinTextField`/`FinSkeleton`/buttons,
      and the `.finCardElevation()`/`.finChartStyle()`/`.finScrollReveal(reduceMotion:)` modifiers.
- [x] Encoded the "no raw Color/.font/magic-number in Features" gate + the intentional exceptions.
- [x] Trigger description: "writing/reviewing SwiftUI UI in FinVault." Cross-refs
      `[[finvault-conventions]]`, points to design-language doc only for token redesign.

**Deliverable:** skill listed; future UI sessions apply the system without loading the full doc. ✅

---

## S-UI-2. Signature polish & motion (✅ mostly done — commit `c8c1a0a`)
**Outcome:** the small motion details that make screenshots/video sell. All low-risk; gate every
animation behind `@Environment(\.accessibilityReduceMotion)`.

- [x] **Home net-worth hero**: counts up 0→value on first appear, tweens on reload. Done by
      swapping the hand-rolled `Text` for `FinAmountText(.hero)` (numericText baked in) driven by
      a `@State heroNetWorth`, with `countUpHero`/`tweenHero` helpers gated on Reduce Motion.
- [x] Replaced file-private `DeltaPill` → shared `FinDeltaPill` (also removed the dead struct).
- [x] **Scroll reveal** on Home section cards via `finScrollReveal(reduceMotion:)`. Helper has been
      **promoted** from a `private` extension in `HomeTabView` to `extension View` in
      `DesignSystem/FinComponents.swift` (now reusable; works on ScrollView children + List rows).
      ✅ **Wealth done** (follow-up session): applied to `WealthRootView` sections and to the rows in
      `ClassHoldingsView`/`SIPsListView`/`GoalsListView` (each got a `reduceMotion` env + per-row
      `.finScrollReveal`). Build green.
- [x] **Haptics**: added `.success` on **payment** success (`Common/PaymentSuccessView.swift`).
      ⚠️ **Surprise:** transfer & unlock success haptics ALREADY exist in their *view models*
      (`Transfer{Confirm,OTP}ViewModel`, `UnlockViewModel` call `Haptics.success()` — a helper
      from **iOSKit**). Adding view-level haptics there would **double-fire** — left them alone.
      So the doc's `.impact(.soft)` on unlock is effectively covered (it's a `.success` today).
- [x] **Empty states** → `FinEmptyState` for holdings (`chart.pie`), goals (`target`, with
      "Create goal" action folded in), SIPs (`calendar.badge.clock`), transactions
      (`list.bullet.rectangle.portrait`). Note: legacy `EmptyStateView` is an **iOSKit** type.
- [x] Build green (FinVault scheme, iPhone 17 Pro sim). Committed `c8c1a0a`.

**✅ Leftover DONE:** `finScrollReveal` promoted to `FinComponents.swift` and applied to
`WealthRootView` sections + `ClassHoldingsView`/`SIPsListView`/`GoalsListView` rows.

**Deliverable:** Home feels alive; empty states designed; Wealth reveal shipped. ✅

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

## S-UI-4. Screenshot + demo capture (✅ done — automated XCUITest harness)
**Outcome:** the visual assets for the README/case study.

- [x] **Automated** instead of manual sim-driving — wrote `FinVaultUITests/ScreenshotTests.swift`.
      Added two tiny app hooks: `-uiTestSkipUnlock` (AppContainer flag → AppCoordinator routes splash
      straight to `.tabs`, skipping the flaky biometric tap) and `-uiTestLight`/`-uiTestDark`
      (FinVaultApp.init forces `preferences.theme`, since theme defaults to `.system`).
- [x] Captured **5 tabs × light + dark = 10 PNGs** (Home/Wealth/Transactions/Accounts/Profile) into
      `marketing/{light,dark}/`. Extracted from the `.xcresult` via `xcrun xcresulttool export
      attachments`. Data = the bundled Ajay-rich fixture set (₹6.55L home, ₹16.4L wealth).
- [x] **Demo GIF** = a light tab-tour montage (`marketing/demo.gif`, built with Pillow — no GIF CLI
      installed). README hero + a light/dark screenshot gallery wired up.

> ⚠️ **Gotchas for next time:** (1) iOS 26.2 sim — drive ONE `XCUIApplication` per test; a
> terminate-then-relaunch dance captured a stale frontmost window. (2) Tapping the unlock CTA/mock
> button under XCUITest didn't advance reliably → the `-uiTestSkipUnlock` route is the robust path.
> (3) The current build serves ONE fixture dataset, so per-persona (Ajay vs Ashish) shots need the
> Supabase live API (`-liveAPI`) — see [[project_s_ui_4_capture]]. Unlock-screen + Transfer-flow +
> AI-analysis-expanded shots are still capturable later by extending the harness.

**Deliverable:** light+dark screenshots of every key screen + a demo clip. ✅

---

## S-UI-5. README + case study (✅ mostly done — LinkedIn post is the only leftover)
**Outcome:** repo reads like a flagship in 60 seconds.

- [x] **README.md** (repo root) — pitch, ASCII architecture diagram (MVVM+Coordinator+Clean+
      Supabase), verifiable **security table with direct file links** (VaultBiometricAuthenticator
      in-repo + SecurityKit/NetworkingKit links to the iOSKit GitHub package), feature list, design-
      system summary, tech stack, local-run steps, 5-persona table, project-docs index. Screenshot/
      GIF spots are HTML-commented placeholders pointing at `marketing/` — uncomment after S-UI-4.
- [x] **Case study** → `FinVault/Documentation/00-Overview/case-study.md` (note: docs live under
      `FinVault/Documentation/`, not repo-root `Documentation/`): problem → constraints → architecture
      decisions → security → design system → AI-agent workflow → outcome.
- [ ] **LinkedIn post** via `/linkedin-post` (check `AboutMe.md` voice): "Senior iOS dev shipping
      with AI agents" angle. ⏳ **Left for you** — voice-dependent, best run interactively with the skill.
- [x] **Retire stale docs**: prepended ⚠️ ARCHIVED banners to `Roadmap.md` + `Progress.md` (they
      described a pre-Supabase APIClient/Live-Repo/**Razorpay** state — contradicts the no-3rd-party,
      no-real-money brief). Banners point to README + REQUIREMENTS + BACKEND_TODO; history kept.

**Deliverable:** README renders on GitHub with diagram + verifiable links. ✅ (hero/GIF after S-UI-4)

---

## S-UI-6. Code-quality signals (✅ done — commit `5f8388e`)
**Outcome:** tests beyond the current Security + Money only.

- [x] **18 VM unit tests** in `FinVaultTests/Features/` (Swift Testing) — Home (6), Wealth (5),
      Transfer (7). Used the existing `Preview*UseCase` stubs + `PreviewFactory` (and a small
      `StubPortfolioUseCase`/`CountingHomeUseCase`) instead of the Mock repos — cheaper, no network.
      Covers load/empty/error states, greeting+initials, onAppear load-once, offer dismissal,
      navigation routing, and transfer `builtRequest` validation. All green (iPhone 17 Pro sim).
- [x] README "Testing" section documents the approach + the `xcodebuild test` command.

**Deliverable:** green test target with VM coverage; README mentions it. ✅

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
