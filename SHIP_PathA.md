# FinVault — Ship Path A (real-user app → TestFlight/App Store)

> **Context:** App is already off mock data on a live Supabase backend (project `ooewiyxjbpjhmvedauut`,
> Tokyo). Auth (email/password), all 15 read repos, direct-REST writes, and 5 Edge Functions are live —
> see `BACKEND_TODO.md` for that history. **Path A** = ship a real-user app (strangers sign up + enter
> own data). Pure engineering, no regulatory/vendor work. This file is the ship checklist; open it at the
> start of each session, do one chunk, mark `[x]`, add a Notes sub-bullet.

---

## C1. Real sign-up + password reset — ✅ DONE (2026-06-17), build SUCCEEDED
Replaced `MockSignUpUseCase` / `MockResetPasswordUseCase` with live GoTrue.
- [x] `SupabaseAuthSession.signUp(name:email:password:)` → `POST /auth/v1/signup` (`full_name` in `data`).
      Handles both server modes: auto-confirm ON → applies session, returns tokens (instant login);
      confirm-email ON (default) → no session → throws `SupabaseAuthFlowError.emailConfirmationRequired`
      (friendly "check your email" banner via `SignupViewModel`).
- [x] `SupabaseAuthSession.resetPassword(email:)` → `POST /auth/v1/recover` (sends reset email).
- [x] `SupabaseEmailPasswordSignUp` / `SupabasePasswordReset` use cases; refactored shared `send(to:body:)`.
- [x] `AppContainer.signUpUseCase` / `resetPasswordUseCase` go live when `supabaseAuthSession` present.
- [x] `AppLoginView`: wired "Forgot password" + added "Create Account"; app-owned `SignUpScreen` +
      `ForgotPasswordScreen` driving the public `factory.makeSignup()` / `makeForgotPassword()` VMs.

**C1 Notes:** Files: `SupabaseAuthSession.swift`, `AppContainer.swift`, `AppLoginView.swift`.
- **Manual/dashboard follow-ups (not code):**
  - For instant-login signup UX, set Supabase → Auth → Email → **"Confirm email" OFF** (else new users must
    confirm via email before first login — the thrown banner already tells them to).
  - Add `finvault://auth-callback` + Site URL to the Auth redirect allowlist for confirm/recovery links.
- [ ] **Follow-up (deferred):** in-app "set new password" screen from the `type=recovery` deep link. Today
      `resetPassword` only triggers the email; completing the reset in-app is unbuilt.

## C3. Certificate pinning + App Attest prod — ⚠️ INFRA DONE, activation pending (2026-06-17)
Pinning was completely unwired: data path used `URLSession.shared` and the validator held an empty hash set.
- [x] Added `AppContainer.pinnedSession` — pinned `URLSession` (via `PinnedURLSessionDelegate`) **only when
      `pinnedSPKIHashes` is non-empty**, else `.shared`. (Attaching the delegate with an empty set would
      reject EVERY TLS challenge → total outage. Default-off is the safe state.)
- [x] Injected `pinnedSession` into `SupabaseREST`, `SupabaseAuthSession`, `SupabaseAIProvider`
      (added a `session:` param to the AI provider). Build SUCCEEDED.
- [ ] **Populate `AppContainer.pinnedSPKIHashes`** — currently `[]`. **CRITICAL TRAP:**
      `CertificatePinningValidator.spkiSHA256` hashes `SecKeyCopyExternalRepresentation` (raw key bytes —
      PKCS#1 for RSA / X9.63 point for EC), **NOT** the DER SubjectPublicKeyInfo. The standard
      `openssl … -pubin -outform der | dgst -sha256 | base64` pipeline in `BACKEND_TODO.md` § S9 produces a
      hash that will **never match**. Capture the real value on-device: log
      `CertificatePinningValidator.spkiSHA256(for:)` over the live `ooewiyxjbpjhmvedauut.supabase.co` chain
      once, paste base64 into the set (leaf + intermediate for rotation safety). Pinning auto-activates.
- [ ] **`FinVault.entitlements`** — no entitlements file exists yet. Needs App Attest
      (`devicecheck.appattest-environment` = production/development) + Apple Sign-In + keychain group. Creating
      the file isn't enough — it must be wired via the `CODE_SIGN_ENTITLEMENTS` build setting (Xcode/pbxproj
      edit; synchronized folders do NOT auto-wire entitlements).
- [ ] Flip `APP_ATTEST_ENFORCED=true` + attach `X-App-Attest-Assertion` on the iOS transfer call.

## C4. App Store review blockers — ✅ MOSTLY DONE (2026-06-17), build SUCCEEDED
- [x] `PrivacyInfo.xcprivacy` created (app target root). Declares: Name, Email, Phone, Physical Address,
      Payment Info, Other Financial Info, User ID — all linked-to-user, not tracking, App Functionality.
      Required-reason API: UserDefaults (CA92.1). `NSPrivacyTracking=false`, empty tracking domains.
- [x] **Account deletion already live + reachable** (Apple 5.1.1(v) satisfied): `ProfileRoute.confirmDeleteAccount`
      → `ConfirmDeleteAccountViewModel` → `DeleteAccountUseCase` → `profileRepository.deleteAllData()` →
      `invokeFunction("delete-account")` Edge Function (audit + hard delete).
- [x] **`PrivacyInfo.xcprivacy` bundles at `.app` root** — verified via synchronized folder (found at
      `FinVault.app/PrivacyInfo.xcprivacy`). Re-check the data-type list against any analytics/3rd-party SDK
      added later.
- [ ] Privacy-policy URL + T&C URL (host + link in app). App Store Connect data-safety form. DPDP/RBI notes.

## C2. New-user first-run experience — ⛔ NOT STARTED (feature-sized, needs a product call)
Seeded personas have data; a real signup lands on **empty tables**.
- Wealth / Transactions / Insights / Goals / SIPs already render `FinEmptyState` gracefully. ✅
- **Gap:** Home tab hides empty sections (no crash) but a brand-new user sees a near-blank Home with **no
  "add your first account" CTA**. Accounts tab likely same.
- [ ] **Decision needed (blocks build-out):** how does a real user get their first data in?
      (a) manual account + balance entry; (b) **statement import** — there's already a `StatementImport`
      feature in flight (`Domain/Entities/StatementImport.swift`, `ImportTransactionsUseCase`, phase1 doc);
      (c) account-aggregator (Path B territory). **Recommend (b)** — partially built already.
- [ ] Add a Home/Accounts top-level empty state with a primary CTA routing into that flow.

## C5. Observability — ⛔ NOT STARTED
- [ ] No-3rd-party-dep default (per global rules): structured `os_log` + `MetricKit` + a user-facing audit-log
      screen (`audit_events` already populated). Sentry only if you approve the dep.
- [ ] Supabase 5xx alert → webhook (dashboard/ops, not code).

## C6. Push notifications (FCM) — ⛔ BLOCKED on a dependency decision
- Needs `firebase-ios-sdk` (Messaging) — **violates the "no 3rd-party deps unless I ask" rule**, so not added.
  `device_tokens` table + `GoogleService-Info.plist` already exist. Also needs APNs `.p8` upload in Firebase
  console (manual). **Decide:** approve Firebase SDK, or use a server-side APNs HTTP/2 path (no client dep).

## C7. ai-analyze 502 — ⛔ OPS, not code
- `ai-analyze` Edge Function is correct but the Anthropic API account has **no credits** (Pro plan ≠ API
  credits). Add pay-as-you-go credit or swap the key, OR confirm the `PerplexityProvider` fallback path works
  on a real run. Cannot be done from the codebase.

---

## Session log
- **2026-06-17:** C1 done (sign-up/reset live + UI). C3 pinning infra wired (default-off, activation =
  on-device hash capture). C4 privacy manifest created + deletion flow verified. All build SUCCEEDED
  (FinVault, Debug, iPhone 17 Pro). C2/C5/C6/C7 documented with the blocker/decision each needs.
