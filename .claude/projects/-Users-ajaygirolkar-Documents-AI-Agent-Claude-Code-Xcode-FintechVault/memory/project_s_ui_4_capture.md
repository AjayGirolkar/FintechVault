---
name: project_s_ui_4_capture
description: How to actually capture S-UI-4 screenshots/demo — sim biometric bypass, the debug login button, and why per-persona data needs live API
metadata:
  type: project
---

S-UI-4 (screenshots/demo) is NOT headless-automatable with `simctl` alone — needs a driven sim.

Facts confirmed 2026-06-08:
- **Biometrics auto-pass on sim**: `FinVault/Data/Security/VaultBiometricAuthenticator.swift`
  defaults to `Mode.alwaysSucceed`, so unlock just works in the simulator (no Face ID enrol needed).
- **Login is LIVE Supabase email/password**, not fixtures. `App/AppLoginView.swift:150` has a
  Debug-only **"Login with Mock (Ajay)"** button that prefills `ajay.test@finvault.app` /
  `Password123!` and hits the live path. Requires `BackendKeys.supabaseURL`+`supabaseAnonKey`
  configured, else `supabaseAuthStack` is nil and login fails.
- **Per-persona DATA** (Ajay rich vs Ashish empty) only differs when the data layer is live:
  `-liveAPI` launch arg or `FINVAULT_USE_LIVE_API=1` (see `DI/AppContainer.swift`). Without it the
  app serves ONE bundled fixture dataset in `Data/Fixtures/JSON/` regardless of who logged in — so
  the UI_TODO line "log in as Ajay vs Ashish" needs live API + seeded Supabase users (Ashish=persona 3).
- Dark mode: `App/FinVaultApp.swift` uses `.preferredColorScheme(preferences.theme.colorScheme)` —
  set theme to System or toggle Settings → Appearance so dark shots flip.

Best automation path next time: write an **XCUITest screenshot harness** (launch, auto-pass unlock,
tap tabs via a11y ids like `home.view`, `XCUIScreen.main.screenshot()`), run once per color scheme.
See [[env_write_tool_crashes]] — create files via Bash heredoc, not Write.
