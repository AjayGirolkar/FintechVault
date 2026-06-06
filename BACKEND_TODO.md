# FinVault — Backend Implementation TODO

> **Context for any session opening this file:**
> Goal: replace bundled JSON fixtures (47 files in `FinVault/Data/Fixtures/JSON/`) with a real Supabase backend so FinVault can ship to App Store with real users. Decisions locked: **Supabase** (Postgres + Auth + Edge Functions + Realtime), **Mumbai region (ap-south-1)**, India-first → US later, auth = Phone OTP + Apple Sign-In + Google Sign-In + Email magic link, **5 seeded test users** (Ajay Girolkar, Shalini Bajpai, Ashish Girolkar, Bhumesh Parate, Swapnil Thawkar).
>
> Existing scaffolding to reuse: `NetworkClient` (iOSKit/NetworkingKit), `RetryPolicy`, `CertificatePinningValidator`, `PinnedURLSessionDelegate`, `KeychainService`, `CryptoService`, `BiometricAuthenticator`, `AppAttestService`, `CacheStore` + 15 `Cached*Repository` decorators, all `Endpoint` impls in `FinVault/Data/Networking/Endpoints/`. DI switch already exists at `FinVault/DI/AppContainer.swift` (env `FINVAULT_USE_LIVE_API=1`, `FINVAULT_API_BASE_URL`).
>
> Strategy doc (full reasoning + alternatives): `~/.claude/plans/the-app-we-have-woolly-blossom.md`. This file is the executable checklist.
>
> **Token-saving rule per session**: load only this file + the feature folder you are touching. Don't re-explore full repo unless explicitly needed.

---

## Session breakdown (each session = standalone, ~1 chunk of work)

Mark `[x]` when done. Each session ends with a 3-line summary + which file(s) changed.

---

### S1. Supabase project bootstrap + repo layout
**Outcome:** Supabase CLI initialized, project linked, `supabase/` folder structure committed.

- [ ] Create Supabase project in **ap-south-1 (Mumbai)** via dashboard. Save URL + anon key + service role key to 1Password.
- [ ] Install Supabase CLI: `brew install supabase/tap/supabase`
- [ ] In repo root: `supabase init` → creates `supabase/` folder
- [ ] `supabase link --project-ref <ref>`
- [x] Add to `.gitignore`: `supabase/.temp`, `supabase/.branches`
- [x] Add `Secrets.Debug.xcconfig` keys (gitignored): `SUPABASE_URL`, `SUPABASE_ANON_KEY` (placeholder values)
- [x] Add same keys to `Secrets.Release.xcconfig` (production project values)
- [x] Update `Info.plist` to expose them: `SUPABASE_URL`, `SUPABASE_ANON_KEY`
- [x] Extend `APIKeys` enum (or new `BackendKeys`) in `FinVault/DI/APIKeys.swift` to read from `Bundle.main.infoDictionary`

**Deliverable:** `supabase/config.toml` committed; xcconfig + Info.plist plumbed.

**S1 Notes (2026-05-10, session 1a — file plumbing):**
- File plumbing done. Manual CLI/dashboard steps remain (see commands below). No project keys yet → `BackendKeys.isConfigured` returns false until xcconfigs filled.
- xcconfig gotcha: `//` in URL is treated as comment → escaped with `$()` prefix. Pattern: `SUPABASE_URL = $()https://xxx.supabase.co`
- Used `BackendKeys` enum (separate from `APIKeys`) instead of putting in iOSKit/Configuration/ — iOSKit has no Configuration module and Supabase config is app-level not framework-level. Revisit if multi-app reuse needed.
- Kept Info.plist key names without `INFOPLIST_KEY_` prefix to match existing CLAUDE/OPENAI/RAZORPAY pattern.

---

### S2. Database schema migrations
**Outcome:** All 18 tables + indexes + foreign keys created; one migration file per logical group for clean review.

- [x] `supabase/migrations/0001_profiles_and_kyc.sql` — profiles, addresses, kyc_status enum
- [x] `supabase/migrations/0002_accounts_and_transactions.sql` — accounts, transactions, balance_history
- [x] `supabase/migrations/0003_cards.sql` — cards (with `encrypted_pan_ref` pointing to KMS)
- [x] `supabase/migrations/0004_wealth.sql` — holdings, sips, goals, portfolio_snapshots
- [x] `supabase/migrations/0005_payments_and_mandates.sql` — beneficiaries, billers, saved_bills, mandates
- [x] `supabase/migrations/0006_notifications_and_audit.sql` — notifications, audit_events, offers
- [x] `supabase/migrations/0007_statements.sql` — statements (with Storage bucket reference)
- [x] `supabase/migrations/0008_indexes_and_constraints.sql` — composite indexes on (user_id, ts), check constraints (balance_minor >= 0 where applicable, currency IN ('INR','USD'))

**Schema rules:**
- Money stored as `bigint` (minor units, e.g. paise) — never `numeric` or `float`.
- All tables have `id uuid PK default gen_random_uuid()`, `user_id uuid REFERENCES auth.users(id) ON DELETE CASCADE`, `created_at timestamptz default now()`, `updated_at timestamptz default now()`.
- Soft delete: add `deleted_at timestamptz` where regulatory retention required (transactions, statements, audit_events).
- Multi-currency ready: every monetary column has companion `currency text` (3-char ISO).

**Apply:** `supabase db push` (against linked remote) or `supabase db reset` (local).

**Deliverable:** schema visible in Supabase dashboard; `supabase db diff` clean.

**S2 Notes (2026-05-10, session 2a — first 2 migrations):**
- 0001 + 0002 drafted. Includes `kyc_status` / `app_theme` / `account_kind` / `txn_direction` enums; `profiles` keyed to `auth.users.id` (1:1, no separate uuid); `notification_preferences` + `payment_preferences` split into 1:1 tables to avoid wide-row updates; `idempotency_keys` table added under 0002 (cross-cutting reminder § "Idempotency"). Common `set_updated_at()` plpgsql function defined in 0001 and reused in 0002 — keep migrations applied in order.
- PAN/Aadhaar: only `*_masked` + nullable `*_cipher_ref` columns. Plaintext NEVER persisted in row (matches Swift comment in `ProfileEntities.swift:29`).
- `accounts.balance_minor` check allows negative for `investment` kind (margin/MTM); checking/savings constrained `>= 0`.
- `transactions` uses partial indexes filtered by `deleted_at is null` so soft-deleted rows don't pollute hot-path scans. Add partitioning by month later if volume warrants.
- `balance_history` has unique `(account_id, as_of_date)` so re-running daily snapshot upsert is safe.
- Cannot apply yet — supabase project not linked (S1 manual step pending). Files apply cleanly once `supabase db reset` runs locally or `supabase db push` after link.
- Remaining S2: 0003 cards, 0004 wealth, 0005 payments/mandates, 0006 notifications/audit/offers, 0007 statements, 0008 indexes/constraints. Deferred to next session per chunk rule.

**S2 Notes (2026-05-12, session 2b — migrations 0003–0008):**
- 0003 cards: enums `card_network` / `card_gradient_hint`. PAN/CVV stored only as `encrypted_pan_ref` / `encrypted_cvv_ref` (KMS keys). Soft delete via `deleted_at`. Active-cards index conditional on `deleted_at is null and is_frozen = false`.
- 0004 wealth: enums `asset_class` (snake_case rather than display strings — store enum, map to `AssetClass.rawValue` in Swift adapter), `sip_status`. Quantities `numeric(24,8)` for fractional shares/grams. Goals→holdings M:N table `financial_goal_holdings`. SIP `cancelled_on` enforced by check vs `status`.
- 0005 payments: `billers` is global catalog (no `user_id`) — RLS allows public read, service_role writes. Beneficiary needs VPA OR (bank+suffix). IFSC regex enforces standard format. `saved_bills` denormalises `biller_name` for fast list rendering.
- 0006 notifs/audit/offers: `audit_kind` enum mirrors `AuditEvent.Kind` Swift cases (snake_case). `audit_events` includes `target_id / old_value / new_value` jsonb to satisfy cross-cutting "Audit" rule. Added `device_tokens` here (S10 dependency).
- 0007 statements: polymorphic owner (`owner_kind in ('account','card')`, `owner_id` un-FK'd). PDF in storage bucket; bucket creation done outside migration (insert into `storage.buckets`). `is_pdf_available` is a generated column.
- 0008 indexes: composite indexes for hot paths (favourites first, top holdings, due-soon mandates/bills). Card-expiry-in-future enforced via trigger (CHECK can't reference `now()`). Helper `cleanup_expired_idempotency_keys()` ready to wire to pg_cron.
- All migrations apply in order on `supabase db reset`. Cannot apply yet — project not linked (S1 manual). Lint: review before push for `auth.users` FK behavior on cascade in test environments.

---

### S3. Row-Level Security (RLS) policies
**Outcome:** every table has `ENABLE ROW LEVEL SECURITY` + owner-only policy; cross-user reads fail.

- [x] `supabase/migrations/0009_rls_policies.sql`
- [x] Pattern per table:
```sql
ALTER TABLE accounts ENABLE ROW LEVEL SECURITY;
CREATE POLICY "owner_select" ON accounts FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "owner_insert" ON accounts FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "owner_update" ON accounts FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "owner_delete" ON accounts FOR DELETE USING (auth.uid() = user_id);
```
- [x] Special tables:
  - `offers`: public read (no user_id filter), insert/update via service role only
  - `audit_events`: insert via service role only (Edge Functions write); select owner-only
  - `notifications`: insert via service role only; select + update (read flag) by owner
- [ ] Test: psql as anon key with `SET LOCAL ROLE authenticated; SET LOCAL request.jwt.claim.sub = '<other-user-uuid>';` → confirm 0 rows on a table where `user_id` is your test user.

**Deliverable:** RLS test script (`supabase/tests/rls.sql`) using `pgtap` or plain SELECTs that proves cross-user isolation.

**S3 Notes (2026-05-12, session 2b):**
- 0009 wires RLS for all tables in 0001–0007. `profiles` keyed by `id` (not user_id) — policies use `auth.uid() = id`.
- Read-derived tables (`balance_history`, `holding_price_history`, `portfolio_snapshots`, `statements`) have owner SELECT only; writes via service_role (Edge Functions populate them).
- `audit_events`: SELECT only for owner; no INSERT policy → only service_role writes.
- `notifications`: owner SELECT + UPDATE (mark read); INSERT via service_role.
- `billers` / `offers`: public SELECT (offers gated by `is_active` + `ends_at`). Writes via service_role.
- `idempotency_keys`: zero policies → fully restricted to service_role (Edge Functions bypass RLS).
- Pending: write `supabase/tests/rls.sql` cross-user isolation test. Defer until project linked + first user inserted, otherwise no test data to assert against.

**S3 Notes (2026-05-12, session 2c):**
- [x] `supabase/tests/rls.sql` written (7 assertion blocks). Uses `set_config('request.jwt.claim.sub', ...)` + role=`authenticated` to mock Supabase auth context — same path `auth.uid()` reads.
- Coverage: cross-user owner isolation across 17 tables + profiles; positive sanity (owner sees own); INSERT WITH CHECK forge-block on beneficiaries; public-read billers/offers; anon blocked from profiles; service_role-only inserts (audit_events, notifications, idempotency_keys) blocked for authenticated.
- Test helper fns `_test_login`/`_test_logout` created + dropped inside same txn → schema clean after run.
- Run: `psql "$SUPABASE_DB_URL" -f supabase/tests/rls.sql` (or `supabase db execute --file ...`). `ON_ERROR_STOP=1` so first failure aborts with exit code.
- Mark last S3 checkbox `[x]` only after first green run vs seeded DB.

---

### S4. Seed 5 test users + realistic data
**Outcome:** running `supabase db reset` produces 5 users with the personas below logged in via OTP `123456`.

- [ ] `supabase/seed.sql` — top of file, create 5 auth.users via `auth.admin.createUser` SQL helper or via `seed_users.ts` Edge migration script.

| # | Name | Phone | Email | Profile |
|---|------|-------|-------|---------|
| 1 | Ajay Girolkar | +919900000001 | ajay.test@finvault.app | Senior iOS engineer, 33. 3 accounts ₹6.5L total, 2 cards, SIP ₹20K/mo, goals (house, retirement), AI portfolio analysis active, 300+ txns |
| 2 | Shalini Bajpai | +919900000002 | shalini.test@finvault.app | Small business owner, 38. 5 accounts ₹18L+, GST mandates, business cards, 500+ txns/mo, FD holdings |
| 3 | Ashish Girolkar | +919900000003 | ashish.test@finvault.app | Student, 22. 1 savings ₹35K, 1 student card, no investments, sparse txn history (entry-state UX) |
| 4 | Bhumesh Parate | +919900000004 | bhumesh.test@finvault.app | Retired investor, 64. 2 accounts, heavy mutual fund + gold + EPF holdings ₹1.2Cr+, no SIPs, dividend payouts |
| 5 | Swapnil Thawkar | +919900000005 | swapnil.test@finvault.app | Marketing manager, 36. 2 accounts ₹3.8L, 3 cards (heavy spender), 4 active mandates, EMI loans, 400+ txns |

- [ ] For each user, seed: profile, 1-2 addresses, accounts, balance_history (90 days), transactions (realistic categories: salary, rent, groceries, fuel, dining, EMI, dividend), cards, holdings (asset class breakdown matching persona), sips/goals/mandates per persona, beneficiaries (2-3 each), notifications (5-10 mix of read/unread), 1-2 saved_bills.
- [ ] Use deterministic UUIDs (e.g. `'00000000-0000-0000-0000-000000000001'`) so re-seeds produce stable IDs for tests.
- [ ] Local OTP override: in Supabase dashboard → Authentication → Providers → Phone, enable "Enable phone sign-ups", set test OTP `123456` for the 5 phone numbers (or use Supabase's "Test OTP" feature).

**Deliverable:** `supabase db reset && supabase db dump --data-only > supabase/seed_snapshot.sql` produces stable output.

**S4 Notes (2026-05-12, session 2c — Persona 1 only):**
- [x] `supabase/seed.sql` skeleton + all 5 `auth.users` rows (deterministic UUIDs `…0001–…0005`, password `Password123!`, phone `+91990000000<N>`).
- [x] Global catalogs: 6 billers (BESCOM, Tata Power, BWSSB, Airtel DTH, ACT Fibernet, LIC), 2 offers.
- [x] Persona 1 — Ajay: profile, prefs (notification + payment), 2 addresses, 3 accounts (₹6.55L total), 90-day balance_history via `generate_series`, 25 transactions across 60 days, 2 cards, 6 holdings (stocks + MF + gold + EPF), 1 active SIP, 2 goals + holding links, 3 beneficiaries, 2 saved_bills, 1 mandate, 6 notifications.
- [ ] Persona 2 (Shalini), 3 (Ashish), 4 (Bhumesh), 5 (Swapnil) — stub TODOs in file. Per session 1 persona to bound context. Use Ajay block as template; substitute UUID `…000<N>` everywhere.

**S4 Notes (2026-05-12, session 2d — Persona 2 Shalini):**
- [x] Persona 2 Shalini block: 5 accounts (current ₹8.25L + GST ₹1.84L + savings ₹3.12L + FD-linked ₹4.18L + Groww ₹85K = ₹18.24L), 2 business cards (₹1Cr + ₹50L limits), 30 biz txns (invoices in, vendor/payroll/GST out), 5 holdings (FD-heavy ₹6.78L FD + MF + ITC + gold), 4 mandates (GST/rent/vendor/LIC), 4 beneficiaries, 6 notifications.
- Enum gotcha: `mandate_frequency` is `'annually'` not `'yearly'` (almost shipped wrong). `asset_class` confirmed includes `fixed_deposit`.
- UUID prefixes used: accounts `a2…`, cards `c2…`, holdings `h2…`, sips `52…`, goals `92…`. Pattern: leading hex digit = persona index, rest `1…000<n>` for sequence.
- Biz pattern divergence from Ajay: txns split across multiple accounts (current for invoices, GST account for tax), `business_income` + `inventory` + `payroll` + `tax` categories not in Ajay set — categories are free-text on `transactions.category`, no enum constraint.

**S4 Notes (2026-05-12, session 2d — Persona 3 Ashish):**
- [x] Ashish block: 1 savings ₹35K, 1 student card (₹20K limit), 30-day balance_history, 10 txns (dad transfer in, mess/Swiggy/books out), 2 family beneficiaries, 4 notifs. No holdings/SIPs/goals/mandates/bills (entry-state UX intentional).
- Enum gotcha #2: `kyc_status` is `'minimum'` not `'minimal'` (almost shipped wrong — Swift uses display string, DB stores enum). Set `kyc_status='minimum'` for student (PAN-only, no Aadhaar).
- UUID prefixes: `a3…/c3…`. No `h3/53/93` lines because no wealth data.

**S4 Notes (2026-05-12, session 2d — Persona 4 Bhumesh):**
- [x] Bhumesh block: 2 accounts (₹6.8L pension + ₹4.2L demat liquid), 1 senior card, 20 txns (pension/dividend/interest in, healthcare/insurance/groceries out), 8 holdings (MF + gold + EPF + FD + NPS = ~₹8.4Cr book value; over the ₹1.2Cr brief — realistic for 64yo retired w/ EPF corpus). No SIPs (drawdown phase). 2 legacy goals.
- Catorgies new for retired profile: `pension`, `dividend`, `interest`, `donation` — confirms `category` is free text.
- `monthly_contribution_minor = 0` on goals is valid — retirees don't add, just track growth.

**S4 Notes (2026-05-12, session 2d — Persona 5 Swapnil):**
- [x] Swapnil block: 2 accounts (₹3.12L salary + ₹68K savings = ₹3.80L), 3 premium cards (Infinia ₹5L + Amex Platinum ₹3.5L + Magnus ₹3L = ₹11.5L credit limit; outstanding ₹3.11L), 35 txns (lifestyle/travel/EMIs/dining heavy), 3 holdings (light — midcap MF + HDFC Bank + EPF), 4 mandates (2 EMIs + maintenance + Cult Fit), 1 SIP, 2 aspirational goals.
- All 5 personas now seeded. Header echo block updated to list all 5 logins.
- Four enum gotchas surfaced across S4b–S4e (caught pre-commit):
  - `mandate_frequency` is `'annually'` not `'yearly'`.
  - `kyc_status` is `'minimum'` not `'minimal'`.
  - `card_network` lowercase only — `'amex'` not `'AMEX'`.
  - `card_gradient_hint` strict set: **only** `teal, cobalt, graphite, rose` — many creative names (emerald/sunrise/amethyst/noir/lava/lagoon) had to be remapped. Update SwiftUI gradient palette if more variety needed; do not invent new tokens here.

**S4 Complete — checkboxes:**
- [x] auth.users seed (all 5) — done in 2c
- [x] Persona 1 Ajay — 2c
- [x] Persona 2 Shalini — 2d
- [x] Persona 3 Ashish — 2d
- [x] Persona 4 Bhumesh — 2d
- [x] Persona 5 Swapnil — 2d
- [ ] OTP override in dashboard (manual step, blocked on S1 link)
- [ ] `supabase db dump --data-only > seed_snapshot.sql` (run after first remote apply)
- File is **idempotent**: top-of-file `delete from auth.users where id in (...)` cascades to all owned rows, so re-runs are safe.
- Column-name gotchas fixed mid-write: `notification_preferences` uses `transaction_alerts/promotional_offers/security_alerts/bill_reminders` (not `push_enabled`/etc); `payment_preferences` uses `per_transaction_limit_minor / large_amount_otp_threshold_minor`; offers table has no `image_name`/`gradient_name`. UUID concat via `::uuid + 1` doesn't work — use literals.
- Manual: in Supabase dashboard → Auth → Phone, set fixed OTP `123456` for the 5 numbers (Supabase "Test OTP" feature).
- Pending: apply via `supabase db push && psql "$SUPABASE_DB_URL" -f supabase/seed.sql` after S1 link done.

---

### S5. iOS Auth wiring (Phone OTP + Apple + Google + Email magic link)
**Outcome:** Replace `MockSignInUseCase` / `MockTokenProvider` with live Supabase Auth.

- [ ] Add `supabase-swift` SPM dependency to iOSKit `Package.swift` (`https://github.com/supabase/supabase-swift`)
- [ ] New `iOSKit/Sources/AuthKit/Live/SupabaseTokenProvider.swift` — implements `TokenProviding`, fetches via `client.auth.session.accessToken`, stores refresh token in Keychain via existing `KeychainService` (key `supabase.refresh_token`, biometric ACL).
- [ ] New `iOSKit/Sources/AuthKit/Live/SupabasePhoneAuthService.swift` — `signInWithOTP(phone:)`, `verifyOTP(phone:token:)`
- [ ] New `iOSKit/Sources/AuthKit/Live/SupabaseSocialAuthService.swift` — Apple Sign-In (`ASAuthorizationAppleIDProvider` → identityToken → `client.auth.signInWithIdToken(provider: .apple, idToken: ...)`); Google Sign-In (use `GoogleSignIn-iOS` SDK or Supabase's `signInWithOAuth(provider: .google)` via ASWebAuthenticationSession).
- [ ] New `iOSKit/Sources/AuthKit/Live/SupabaseEmailLinkAuthService.swift` — `client.auth.signInWithOTP(email:)` (magic link)
- [ ] **App Store compliance**: add Apple Sign-In capability to `FinVault.entitlements` (`com.apple.developer.applesignin = [Default]`). Required because Google is offered (Guideline 4.8).
- [ ] Add `URL Types` in Info.plist for Google + magic link redirect: `finvault://auth-callback`
- [ ] Update `AppContainer` — when `useLiveAPI` true, inject Supabase variants instead of Mock variants for: `signInUseCase`, `tokenProvider`, `socialAuthService`, `phoneAuthService`, `emailLinkAuthService`, `authUserStore`.
- [ ] Update `NetworkClient.live` configuration to attach `Authorization: Bearer <jwt>` header from `tokenProvider` on every request.
- [ ] Auto-refresh: tokenProvider listens to `auth.onAuthStateChange` → updates Keychain → emits new token to NetworkClient.
- [ ] **Smoke test**: launch app with `-liveAPI`, sign in as Ajay via phone OTP, confirm JWT obtained and stored in Keychain (verify via Keychain Access on simulator).

**Deliverable:** all 5 personas can sign in via at least 1 method each.

**S5 Notes (2026-06-03 — email/password auth wired; the "no data / profile error" fix):**
- **Root cause of empty screens + "something went wrong" on Profile:** `signInUseCase` was still
  `MockSignInUseCase()`, so email/password login produced **no Supabase session**. `SupabaseREST` then
  fell back to `Bearer <anonKey>` → `auth.uid()` null → every RLS-scoped read returned `[]` (public
  `billers`/`offers` still worked). Verified against the live project: service_role row counts are
  healthy (5 profiles, 13 accounts, 120 txns, 390 balance pts…), anon returns `[]` on `accounts`, and a
  real persona JWT returns all rows. Backend/RLS/seed were correct — the gap was 100% the iOS token.
- **Fix (app target only — no iOSKit edit, no `import Supabase`, no pbxproj change):**
  - [x] `SupabaseAuthSession` (`Data/Networking/SupabaseAuthSession.swift`) — actor conforming
    `TokenProviding`; signs in via GoTrue REST `POST /auth/v1/token?grant_type=password`, holds the
    access token in memory, auto-refreshes via `grant_type=refresh_token`, persists the refresh token to
    Keychain (`.whenPasscodeSetThisDeviceOnly` → silent, no biometric prompt) and rehydrates on launch
    in `startObservingAuthChanges()`.
  - [x] `SupabaseEmailPasswordSignIn` (same file) — live `SignInUseCasing` backed by the session.
  - [x] `AppContainer`: new `supabaseAuthSession`; `supabaseREST` + `aiProvider` + `tokenProvider` +
    `signInUseCase` all now route through it (was the iOSKit `stack.tokenProvider`, which never surfaces
    the access token — only persists the refresh token).
  - [x] `AppCoordinator.logout()` now calls `tokenProvider.clearTokens()` (was leaking the session).
  - [x] `ProfileRootView` `.error` state now shows a **Log Out** button so a load failure never traps
    the user (the loaded state already shows name + all sections + logout).
  - [x] **`AppLoginView` (`App/AppLoginView.swift`) — new app-owned sign-in screen, replaces iOSKit
    `AuthRootView` for the `.auth` route.** iOSKit's `LoginView` collected email+password but its primary
    button routed to the **phone OTP** flow (`validateForOtp()`), never calling `LoginViewModel.signIn()`
    — so password login was unreachable and OTP had no code source. `AppLoginView` uses the public
    `factory.makeLogin()` and wires a real **Login** button → `signIn()` → live email/password. OTP stays
    reachable via a "Continue with OTP" button that presents the unchanged iOSKit `AuthRootView` in a
    sheet (works once the Supabase phone provider + Test-OTP are configured). Verified rendering in-sim.
- **Why not the iOSKit `SupabaseTokenProvider`:** it's backed by the supabase-swift `SupabaseClient`,
  which the app can't drive (supabase-swift is a *transitive* dep of the pinned remote iOSKit package —
  not importable in the app target). So the app owns its own token actor.
- **Still on the client-session path (NOT wired to data reads):** phone OTP / email-link / social. Route
  those through `SupabaseAuthSession` too when real-user auth lands. Test personas use **email/password**
  (`Password123!`); phone OTP also needs the dashboard Test-OTP step (still `[ ]`).
- Build **SUCCEEDED** (FinVault scheme, Debug, iPhone 17 Pro sim). Login as `ajay.test@finvault.app`
  should now load 3 accounts + profile + 25 txns. **Runtime sign-in not yet exercised in-sim this
  session** — GoTrue + REST round-trip verified via curl; the Swift path mirrors it.

---

### S5.5 — Remote pushed + Billers wired (2026-05-13)

**Done this session:**
- Linked CLI to project `ooewiyxjbpjhmvedauut` (Tokyo region, not Mumbai — note divergence from strategy doc).
- `supabase db push` applied all 9 migrations (0001–0009).
- Seed bug fixed: 38 UUIDs starting `h` (not hex) rewritten to `b` prefix in `supabase/seed.sql`.
- `psql -f supabase/seed.sql` via pooler `aws-1-ap-northeast-1.pooler.supabase.com:6543` — 5 personas + 6 billers + 2 offers + per-persona data inserted.
- Verified via REST: anon GET `billers` returns 6 rows; anon GET `accounts` returns `[]` (RLS works).
- xcconfig URL escape fixed (`https:/$()/host` form, was breaking on `//` comment parse).
- Added `FinVault/Data/Networking/SupabaseREST.swift` — minimal PostgREST actor (`apikey` + `Bearer` headers, `convertFromSnakeCase` decoder).
- Migrated `LiveBillersRepository` to use `SupabaseREST` w/ `BillerRow` DTO + enum mapping (`credit_card` ↔ `creditCard`, `municipal_tax` ↔ `municipalTax`).
- `AppContainer.supabaseAuthStack` + `supabaseREST` now **decoupled from `useLiveAPI`** — both go live whenever Supabase keys present. Auth always live.
- `.supabase.env` + `.supabase.env.example` + `.gitignore` updates: CLI secrets separated from app xcconfig.
- Build: `xcodebuild … Debug build` **succeeded**.

**Pattern for next sessions — copy this template per repo:**
1. Build DTO struct in repo file matching DB columns (camelCase props, decoder handles snake→camel via `convertFromSnakeCase`).
2. For any enum where Swift raw ≠ DB enum label (snake_case), add static `dbValue(for:)` + `swiftCategory(for:)` mapping.
3. Replace `apiClient.request(...)` with `rest.select(from: "<table>", query: [...])`.
4. Cross-user reads auto-filtered by RLS; explicit `user_id=eq.<uuid>` only for index hint.
5. Writes (insert/update/delete) → extend `SupabaseREST` with `insert`/`update`/`delete` methods; or use Edge Function for transactional ops.
6. RPC-style endpoints (transfer, mark-all-read, etc.) → Supabase Edge Function, deferred.

### S6. Wire 3 priority repos to Supabase (Accounts, Transactions, Cards)
**Outcome:** Home dashboard fully driven by Supabase data, not bundle JSON.

- [ ] Update `AccountsEndpoint.swift` paths: `/api/v1/accounts` → `/rest/v1/accounts?select=*` (PostgREST format)
  - OR keep paths and create lightweight Edge Function aliases — pick PostgREST direct for simplicity.
- [ ] Same for `TransactionsEndpoint.swift`, `CardsEndpoint.swift`
- [ ] PostgREST nuances to handle in `LiveAccountsRepository` (and others):
  - Filtering: `?user_id=eq.<uuid>` (RLS auto-filters, but explicit query uses indexes)
  - Pagination: `Range: 0-49` header → 206 response with `Content-Range`
  - Sort: `?order=ts.desc`
  - Joins: `?select=*,transactions(*)` for nested
- [ ] Decide: use PostgREST directly OR add a thin `.toQueryParams()` translator in each Endpoint. Recommend translator to keep call sites clean.
- [ ] Verify `Cached*Repository` decorators work unchanged (they pass through to Live).
- [ ] **Smoke test**: launch as Ajay → home shows 3 accounts, 300+ txns paginate correctly, cards list loads. Compare to seed values.

**Deliverable:** Accounts/Transactions/Cards live; remaining 12 repos still on mock fixtures.

---

### S7. Wire remaining 12 repos
**Outcome:** Every `Live*Repository` hits Supabase.

- [ ] Per repo: update Endpoint paths, run smoke test as each persona, verify data matches seed.
- [ ] Order (lowest risk first): UserProfile, Addresses, Notifications, Offers, Beneficiaries, Goals, Holdings, Portfolio, SIPs, Mandates, Statements, Billers.
- [ ] Notifications: also wire Supabase Realtime subscription (`client.channel("notifications:user_id=eq.\(uid)").on(.insert) { ... }`) → push into existing `NotificationsRepository` stream.
- [ ] Offers: anonymous fetch (no auth required) — confirm RLS allows public select.
- [ ] Statements PDF: store in Supabase Storage bucket `statements` (private, signed URL on demand), `statements.pdf_path` holds storage object key.

**Deliverable:** zero references to bundle JSON in production code path. `useLiveAPI` becomes default for Release builds.

---

### S8. Edge Functions (sensitive ops — never client-direct) — ✅ DEPLOYED + transfer verified (2026-06-04)
**Outcome:** Server-mediated mutations for ledger integrity, key protection, attest verification.

- [x] `supabase/functions/transfer/index.ts` — gateway (auth + attest + validation); the atomic work
      (debit + credit + 2 txn rows + 1 audit_event + idempotency) is the `execute_transfer` RPC in
      **migration 0010**, not the function. **iOS wired** (`LiveAccountsRepository.applyTransfer`).
- [x] `supabase/functions/pay-bill/index.ts` — gateway → `execute_bill_payment` RPC (0010). Biller/BBPS
      settlement still stubbed (call provider before the RPC later). iOS payments repo still Mock (not wired).
- [x] `supabase/functions/ai-analyze/index.ts` — `{ portfolio_summary, prompt_kind }` → Anthropic
      Messages API with server-side `ANTHROPIC_API_KEY`. **Non-streaming JSON** for now (SSE = follow-up).
      iOS still on `PerplexityProvider` — provider switch not wired this session.
- [x] `supabase/functions/verify-app-attest/index.ts` — standalone endpoint; **stub verifier** (parity
      with the iOS degraded path). Real Apple flow = S9.
- [x] `supabase/functions/_shared/` — `cors.ts`, `http.ts` (json + pg-error→HTTP mapping), `auth.ts`
      (user-scoped + admin clients), `attest.ts` (gate, `APP_ATTEST_ENFORCED` toggle). (Named `_shared/*`
      not `middleware.ts`; rate-limit deferred.)
- [x] `supabase/functions/delete-account/index.ts` — audit + service-role `auth.admin.deleteUser`
      (cascade). Hard delete; 30-day soft-delete grace = S12 follow-up.
- [x] `config.toml` — `[functions.*]` entries (verify_jwt = true) for all five.
- [x] **Deploy — DONE (2026-06-04, project `ooewiyxjbpjhmvedauut` Tokyo).**
      - Migration **0010 applied** via Tokyo pooler psql (`execute_transfer` + `execute_bill_payment`,
        both `SECURITY DEFINER`). Direct `db.<ref>.supabase.co:5432` is **IPv6-only → times out** on this
        network; must use the pooler `aws-1-ap-northeast-1.pooler.supabase.com:6543`. (Fixed `.supabase.env`
        `SUPABASE_DB_URL_POOLER` — it had the wrong region `aws-0-ap-south-1`, the ENOTFOUND trap.)
      - **All 5 functions deployed** with `supabase functions deploy … --use-api` (no Docker needed —
        `--use-api` bundles server-side; the box has no running Docker).
      - **Secrets set** (`supabase secrets set --env-file`, key never in argv): `ANTHROPIC_API_KEY` =
        the existing `CLAUDE_API_KEY` (`sk-ant…`) from `Secrets.Debug.xcconfig`; `APP_ATTEST_ENFORCED=false`.
      - **transfer runtime-verified** as Ajay persona (anon JWT, RLS+attest-unenforced path): ₹1
        checking→savings → 200, balances moved (42500000→42499900 / 19000000→19000100), **2 ledger rows**
        (debit carries idempotency_key, credit `null` — matches the unique index), **1 audit_event**
        `transfer_succeeded/success`, **idempotency** re-call with the same key returned the *same* debit
        txn id (no double-debit) + stored response_body. **Seed restored** (balances reversed, test
        txns/audit/key deleted) — DB left pristine.
      - ⚠️ **`ai-analyze` deployed + wired correctly but returns 502** — Anthropic replied *"credit balance
        too low"*. The function/secret/round-trip are RIGHT; the **Anthropic API account has no credits**
        (Pro plan ≠ API credits — needs pay-as-you-go top-up). No code fix; add API credits or swap the key.
        iOS `SupabaseAIProvider` will get the 502 → ensure it falls back to Perplexity gracefully (S8 note
        says Perplexity is fallback-only; confirm the fallback path on a real run).
      - **Not runtime-tested:** `pay-bill` (same gateway+RPC shape as transfer — needs a `saved_bill`),
        `verify-app-attest` (stub returns ok), `delete-account` (destructive — would delete a persona).
- [x] Switch iOS AI to `ai-analyze` (drop on-device AI key) — `SupabaseAIProvider` hits
      `${SUPABASE_URL}/functions/v1/ai-analyze` with the Supabase JWT; `AppContainer.aiProvider`
      prefers it whenever Supabase keys are present (Perplexity is now fallback-only). `ai-analyze`
      generalised to a chat proxy (`{ messages, system_prompt, max_tokens }` → `{ text }`) so it's a
      drop-in for the public `AIProviding` contract. Streaming yields the whole body once (SSE = follow-up).
      ⚠️ **GOTCHA (cost me a 10-min build): `iOSKit` is a *remote* pinned SPM package**
      (`github.com/AjayGirolkar/iOSKit`, `XCRemoteSwiftPackageReference`), built from a DerivedData
      checkout — **editing the local `iOSKit/` working copy does NOT affect the FinVault build.** New
      shared code must be pushed to that repo + the pin bumped. So `SupabaseAIProvider` lives in the
      **app target** (`Data/Networking/`, next to `SupabaseREST`) — app-specific backend glue conforming
      to AIKit's public protocol. Same rule for any future iOSKit change.
- [ ] Attach `X-App-Attest-Assertion` on the iOS transfer call (header support exists in `_shared/attest`;
      iOS currently sends none → unenforced/degraded path). Wire once App Attest is enforced (S9).

**S8 Notes (2026-06-02):** iOS build **SUCCEEDED**. The keystone (transfer) is end-to-end wired + compiles.
- **Atomicity via RPC, not the function.** Edge Functions can't wrap multi-statement work in one txn
  cleanly, so `0010_edge_function_rpcs.sql` holds `execute_transfer` + `execute_bill_payment` as
  `SECURITY DEFINER` plpgsql. Definer bypasses RLS, so each re-checks `auth.uid()` itself and writes the
  service-role-only tables (`audit_events`, `idempotency_keys`). The functions are thin gateways.
- **Idempotency gotcha:** `transactions_idempotency_idx` is unique on `(user_id, idempotency_key)`, so a
  transfer's **two** rows can't share the key — only the **debit** row carries it, credit row = `null`.
  Key is claimed up-front (insert → on `unique_violation` return the stored response / "in_progress"),
  whole body is one txn so a mid-flight error rolls back the claim → safe retry.
- **`transactions.append` is now a live no-op** (was a stub) — the transfer RPC already writes both ledger
  rows; `SubmitTransferUseCase` still calls `append` after `applyTransfer`, and inserting there would
  double the debit. Documented in the repo. (There *is* a `transactions_owner_insert` RLS policy, so the
  guard is behavioural, not enforced by RLS.)
- **`SupabaseREST.invokeFunction(_:body:idempotencyKey:)`** added (POST `/functions/v1/<name>`, reuses
  `applyAuthHeaders`, optional `Idempotency-Key`). `applyTransfer` generates a per-call UUID key — a
  *stable* key across retries would need threading it through `TransferRequest` (domain change, deferred).
- **Not runtime-verified** (no `supabase start` / deno here; CLI not on PATH). TS is unlinted locally.

**Deliverable:** no API keys for 3rd-party services on device; all mutations server-verified. *(Code in place;
realised once deployed + the iOS AI-provider switch lands.)*

---

### S9. Certificate pinning + production App Attest entitlement
**Outcome:** App rejects MITM; App Attest enforced in production builds.

- [ ] Get SPKI SHA-256 hashes for `*.supabase.co`:
```bash
echo | openssl s_client -servername <ref>.supabase.co -connect <ref>.supabase.co:443 2>/dev/null \
 | openssl x509 -pubkey -noout \
 | openssl pkey -pubin -outform der \
 | openssl dgst -sha256 -binary | base64
```
- [ ] Pin both leaf + intermediate (rotation safety). Add to `AppContainer.certificatePinningValidator` initialization.
- [ ] Pin Apple App Attest endpoint, Google Sign-In endpoints similarly.
- [ ] `FinVault.entitlements` (create if missing):
  - `com.apple.developer.devicecheck.appattest-environment = production` (Release) / `development` (Debug)
  - `com.apple.developer.applesignin = [Default]`
  - `keychain-access-groups = ["$(AppIdentifierPrefix)com.ajaygirolkar.finvault"]`
- [ ] Test pinning: run with `mitmproxy` cert installed → confirm requests fail with `URLError.cancelled`.

**Deliverable:** TestFlight build passes pinning + App Attest checks.

---

### S10. Push notifications (FCM via existing Firebase config)
**Outcome:** Server pushes notification → device receives + displays.

- [ ] Reuse existing `GoogleService-Info.plist` (already in `FinVault/Resources/`).
- [ ] Add `firebase-ios-sdk` SPM dependency (Messaging only, not Firestore/Auth).
- [ ] Configure APNs key in Firebase console; upload `.p8`.
- [ ] iOS: `UNUserNotificationCenter.current().requestAuthorization(...)`, register for remote notifications, capture FCM token, POST to Supabase `device_tokens` table.
- [ ] Server: Supabase Edge Function `notify-user/index.ts` — given `user_id` + payload, fetch tokens from `device_tokens`, call FCM HTTP v1 API.
- [ ] Triggers: SIP execution, large transaction (>₹10K), bill due, mandate failure → DB trigger fires Edge Function via `pg_net`.
- [ ] Add `Background Modes → Remote notifications` to Info.plist.

**Deliverable:** trigger an SIP exec from Edge Function → device gets notification within 5s.

---

### S11. Observability + monitoring
**Outcome:** Errors surface, slow queries flagged, login failures alert.

- [ ] Sentry iOS SDK in iOSKit, DSN in xcconfig. Wrap `NetworkClient` errors + crash handler.
- [ ] Supabase Logs → set up alert: 5xx rate >1% over 5min → Slack webhook.
- [ ] Postgres slow query log: `log_min_duration_statement = 500`. Review weekly.
- [ ] Cron-style health check Edge Function pinging key endpoints every 5min.
- [ ] App-level audit log surface: a screen for user to view their `audit_events` (already in schema).

**Deliverable:** dashboard URL bookmarked; first error captured and triaged.

---

### S12. TestFlight + App Store submission prep
**Outcome:** Submitted for review.

- [ ] Privacy Manifest (`PrivacyInfo.xcprivacy`) — declare data types collected, tracking domains, required reasons APIs (Keychain, UserDefaults, FileManager).
- [ ] App Store data safety: phone, email, financial info → linked to user, used for app functionality.
- [ ] Sign-in compliance check: Apple Sign-In present alongside Google ✅.
- [ ] DPDP/RBI checks: privacy policy URL, T&C URL, data deletion flow (`/Settings/Delete Account` → calls Edge Function `delete-account` → 30-day soft delete).
- [ ] Account deletion flow visible in app (Apple Guideline 5.1.1(v) requirement).
- [ ] TestFlight beta with all 5 mock users + at least 3 real internal testers.
- [ ] Load test: k6 → 100 RPS sustained for 15min on read-heavy endpoints; p95 <500ms target.
- [ ] Submit for review.

**Deliverable:** review queued.

---

## Data layer migration (Live repos → SupabaseREST)

**Status:** ✅ **All read migrations DONE.** `billersRepository` (reference) + Batch 1 (accounts, addresses,
userProfile, goals) + Batch 2 (portfolio, holdings, sips, notifications) + Batch 3 (cards, transactions,
mandates, beneficiaries) + **Batch 4** (offers, statements) all read through `SupabaseREST`. **Zero repos
left on the old `apiClient` path.**

✅ **Leftover table-backed reads DONE (2026-06-03).** The four reads that were still stubbed *despite*
their tables being seeded are now live: `accounts.balanceHistory` (reads `balance_history`),
`accounts.netWorthHistory` (reads all rows, sums per day client-side — no RPC), `billers.savedBills`
(reads `saved_bills`), `holdings.linkedSIPs` (reverse-lookup on `sips.linked_holding_id` via the
injected SIPs repo, so SIP→domain mapping is reused not duplicated). iOS build **SUCCEEDED**. The only
stubs that remain are the ones genuinely blocked on missing infra (NOT direct-REST migratable) —
`cards.fetchPAN` (KMS decrypt), `cards.recentTransactions` (no card↔txn FK in schema),
`billers.fetchBill` (external BBPS call → Edge Function), `userProfile` support tickets (no table). See
§ "Leftover reads Notes" below.

✅ **Direct-REST writes DONE (2026-06-02).** `SupabaseREST` now has `insert`/`update`/`delete` +
`currentUserID()`; all owner-RLS-safe mutations are unstubbed (notifications, SIP status, goals
upsert/delete, mandate create/revoke, beneficiary CRUD, address upsert/delete/setPrimary, profile +
payment-prefs edits). See § "Writes — next session" notes below.

✅ **S8 Edge Functions — DEPLOYED + transfer verified (2026-06-04).** `transfer` + `pay-bill` + `ai-analyze`
+ `verify-app-attest` + `delete-account` written, atomic ledger RPCs in migration 0010, `config.toml`
wired. `SupabaseREST.invokeFunction` added; `accounts.applyTransfer` now calls the `transfer` function and
`transactions.append` is a live no-op (server owns ledger writes). iOS build SUCCEEDED. See § S8 notes.
`profiles.deleteAllData` now invokes the `delete-account` function. ✅ **iOS AI switched to `ai-analyze`**
(`SupabaseAIProvider`) — on-device AI key dropped when Supabase is configured.
**Deploy done:** 0010 applied (Tokyo pooler), all 5 functions deployed (`--use-api`, no Docker), secrets
set (`ANTHROPIC_API_KEY`=`CLAUDE_API_KEY`, `APP_ATTEST_ENFORCED=false`), **transfer end-to-end verified**
(₹1, idempotency, audit, seed restored). ⚠️ **`ai-analyze` 502 = Anthropic account out of API credits**
(code/wiring correct — needs credit top-up, not a fix). **Still stubbed:** `cards.fetchPAN` — **deferred,
blocked on KMS infra** (no key-management set up; `encrypted_pan_ref` is a placeholder, seed has no real
ciphertext — a decrypt Edge Function would have nothing to decrypt; needs a KMS decision first: Supabase
Vault/pgsodium vs external KMS). Support tickets (no table). **Remaining S8:** add API credits (or swap AI
key); attach `X-App-Attest-Assertion` on the iOS transfer call once App Attest enforced (S9).

**Goal per repo:** rewrite `Live<X>Repository` to take `rest: SupabaseREST` instead of
`apiClient: NetworkClient`, query the Postgres table directly, and rewire the
`AppContainer` property to the `if let rest = supabaseREST { Cached(Live(rest:)) } else { Mock }`
form. Domain models stay untouched.

### Reference pattern — copy from `LiveBillersRepository.swift`
1. `init(rest: SupabaseREST)` (drop `apiClient`).
2. Define a private `struct <X>Row: Decodable` matching DB columns. Decoder already does
   `convertFromSnakeCase` + `.iso8601`, so `requires_consumer_number` → `requiresConsumerNumber`
   for free. Only add a Row/DTO when DB shape ≠ domain shape or enums diverge.
3. Query: `try await rest.select(from: "<table>", query: [("select","*"), ("is_active","eq.true"), ...])`.
   PostgREST filters are `column` → `op.value` pairs, e.g. `("category","eq.credit_card")`,
   `("user_id","eq.\(uid)")`, `("order","ts.desc")`, `("limit","50")`.
4. Map `Row → Domain` with `.compactMap`. **Enum divergence** (Swift camelCase vs DB snake_case):
   add `dbValue(for:)` / `swiftCategory(for:)` static helpers like Billers does — never change
   the domain enum's rawValue.
5. Anything with no table read (RPCs, writes, fetch-by-id against external systems) stays stubbed:
   `throw NetworkError.invalidURL` or `return []`, with a `// TODO: Edge Function / RPC` note.
6. In `AppContainer.swift` swap the property body to the `supabaseREST` form (see `billersRepository`,
   ~line 100). Leave `MockX` as the no-keys fallback.
7. `Cached<X>Repository` wrappers already exist in `Data/Cache/` — reuse, don't recreate.
   They're typed on the concrete `Live<X>Repository`, so keeping the type name + method
   signatures means they compile unchanged after the `apiClient:` → `rest:` swap.

**Two gotchas that hit every money/date table (locked in Batch 1):**
- **Money:** DB columns are `*_minor` `bigint` (paise); `Money.amount` is a major-unit `Decimal`.
  Convert in the Row→Domain map: `Money(amount: Decimal(row.fooMinor) / 100, currencyCode: row.currency)`.
  Decode the column as `Int` in the Row DTO.
- **Bare dates:** Postgres `date` columns (`target_date`, `date_of_birth`, `as_of_date`) are
  time-less → decode them as `String` in the Row DTO and convert with `DateOnly.parse(_:)`
  (`Data/Networking/DateOnly.swift`).
- **timestamptz:** decode as `Date` directly. The shared decoder uses a `.custom` strategy
  (Batch 2 fix) that handles **fractional seconds** — needed because `now()`-seeded values carry
  microseconds, which the stock `.iso8601` strategy rejects. Don't decode timestamptz as `String`.

### Batch 1 — clean tables (no/low enum mapping). Do first to lock the pattern. ✅ DONE (2026-06-01)
- [x] `accountsRepository` → `LiveAccountsRepository`, table `accounts` (migration 0002).
      `fetchAccounts` live. `balanceHistory`/`netWorthHistory`/`applyTransfer` stubbed (see notes).
- [x] `addressesRepository` → `LiveAddressesRepository`, table `addresses` (0001). `fetchAll` live; writes stubbed.
- [x] `userProfileRepository` → `LiveUserProfileRepository`, table `profiles` (0001), RLS = `auth.uid() = id`.
      `fetchProfile` + `fetchPaymentPreferences` live; writes/tickets/delete stubbed.
- [x] `goalsRepository` → `LiveGoalsRepository`, table **`financial_goals`** (0004). `fetchAll` live (with
      embedded linked holdings); `upsert`/`delete` stubbed.

**Batch 1 Notes (2026-06-01):** build **SUCCEEDED** (FinVault scheme, Debug, iOS Simulator).
- **Table-name gotcha:** goals table is `financial_goals`, *not* `goals` as the batch list said. Used the real name.
- **Money minor units + bare-date parsing** surfaced here → both now documented in the reference
  pattern above, plus a shared `DateOnly` helper added at `FinVault/Data/Networking/DateOnly.swift`
  (reuse it in every later batch — don't re-derive). Project uses Xcode synchronized folders, so new
  files auto-join the target (no pbxproj edit).
- **No enum mapping needed** in Batch 1: `account_kind` (checking/savings/investment) and `kyc_status`
  (full/minimum/pending/rejected) DB enums already equal the Swift `rawValue`s. Decoded as `String` →
  `Kind(rawValue:)` / `KYCStatus(rawValue:)`, `compactMap` to skip unknowns.
- **Goals linked holdings:** fetched via PostgREST embed `select=*,financial_goal_holdings(holding_id)`.
  The M:N table has its own owner-select RLS policy (derives ownership via parent goal) so the embed returns rows.
- **Payment prefs:** if no `payment_preferences` row exists, repo returns the 0001 migration column
  defaults (₹1L / ₹5L / ₹10K) rather than throwing — graceful for personas that never customised limits.
- **`fetchSupportTickets` returns `[]`** — no `support_tickets` table in schema yet (add in a later migration).
- **Decoupled from `useLiveAPI`:** all 4 now use the `if let rest = supabaseREST { Cached(Live(rest:)) } else { Mock }`
  form, matching billers — they go live whenever Supabase keys are present, same as auth.
- **Not yet verified against seeded data** (no `supabase start` run this session). Compiles + wired; runtime
  check vs a seeded persona is the open item before checking the per-session checklist's step 3.

### Batch 2 — wealth group (shared migration 0004, possible status enums) ✅ DONE (2026-06-01)
- [x] `holdingsRepository` → `LiveHoldingsRepository`, table `holdings` (0004). `fetchHoldings(for:)` live
      with `asset_class` enum mapping; `fetchDetail` live (holding + price history); `linkedSIPs` stubbed `[]`.
- [x] `sipsRepository` → `LiveSIPsRepository`, table `sips` (0004). `fetchAll`/`fetchDetail` live with
      `sip_status` → `SIP.Status` mapping (cancelled carries bare-date `cancelled_on`). `updateStatus` stubbed (write).
- [x] `notificationsRepository` → `LiveNotificationsRepository`, table `notifications` (0006). `fetchAll`/
      `unreadCount` live. `markRead`/`markAllRead` stubbed (owner UPDATE writes).
- [x] `portfolioRepository` → `LivePortfolioRepository`. **Composed** from holdings+sips+goals repos (mirrors
      `MockPortfolioRepository`) + `portfolio_snapshots` for `netWorthHistory`. `fetchSnapshot` live.

**Batch 2 Notes (2026-06-01):** build **SUCCEEDED** (FinVault scheme, Debug, iPhone 17 Pro sim).
- **timestamptz fractional-seconds bug (would have broken at runtime):** seed sets every `ts` via
  `now() - interval '...'`, so PostgREST returns microsecond-precision `2026-…T..:..:..+00:00`. The shared
  `.iso8601` decoder strategy **rejects fractional seconds** → notifications decode would have thrown. Fixed
  in `SupabaseREST` — replaced `.iso8601` with a `.custom` strategy that tries `[.withInternetDateTime,
  .withFractionalSeconds]` then plain. (Batch 1's "timestamptz decodes as Date fine" claim was untested —
  it never decoded a timestamptz column. This now actually works for any `Date` field; transactions `ts`
  in Batch 3 benefits too.)
- **asset_class mapping** (the flagged gotcha): DB enum is snake_case (`mutual_fund`, `fixed_deposit`) but
  `AssetClass.rawValue` is a **display string** (`"Mutual Funds"`). Added `dbValue(for:)`/`swiftAssetClass(for:)`
  in `LiveHoldingsRepository` — query filters by snake_case, decode maps back. Never touch the domain rawValue.
- **sip_status** is plain (`active`/`paused`/`cancelled`) → mapped to the associated-value `SIP.Status`;
  `cancelled` reads `cancelled_on` (bare `date` → `DateOnly`).
- **notification deeplink needs NO mapping** — DB `notification_deeplink` labels equal `AppNotification.DeepLink`
  rawValues exactly (`wealth/transactions/accounts/profile/none`). `DeepLink(rawValue:) ?? .none`.
- **Portfolio is composed, not table-direct:** `portfolio_snapshots` only stores net-worth + deltas, *not*
  assetClasses/sips/goals (all non-optional on the domain `PortfolioSnapshot`). So `LivePortfolioRepository`
  takes the holdings/sips/goals repos via DI and aggregates client-side (same math as the Mock), reusing
  their enum/date mapping instead of re-deriving 3 more DTOs. Per-class holdings fetched in parallel via
  `withThrowingTaskGroup`. AppContainer wires it with the already-Cached sibling repos.
- **Empty-history reality:** `portfolio_snapshots` and `holding_price_history` are **not seeded** → live
  `netWorthHistory` and holding-detail `priceHistory` return `[]` for now (the net-worth chart / detail
  sparkline render empty until an S8 aggregate job populates those tables). Code is correct & ready; data isn't.
- **Not yet verified against seeded data** (no `supabase start` this session) — compiles + wired. Runtime
  check vs a seeded persona is the open item (same as Batch 1's outstanding step 3).
- `unreadCount` uses `select=id&is_read=eq.false` then `.count` (no PostgREST `count=exact` header support in
  `SupabaseREST` yet) — fine for the seeded volume (≤10 notifs/persona).

### Batch 3 — enum-heavy / DTO required ✅ DONE (2026-06-01)
- [x] `cardsRepository` → `LiveCardsRepository`, table `cards` (0003). `fetchAll`/`fetchDetail` live
      (active rows only, `deleted_at is.null`). `fetchPAN` stubbed (KMS decrypt — Edge Function);
      `recentTransactions` stubbed `[]` (no card→txn link in schema).
- [x] `transactionsRepository` → `LiveTransactionsRepository`, table `transactions` (0002). `transactions(for:limit:)`
      live (paginated `order=ts.desc`+`limit`, `deleted_at is.null`). `append` stubbed (ledger write).
- [x] `mandatesRepository` → `LiveMandatesRepository`, table `mandates` (0005). `fetchAll`/`fetchDetail` live.
      `create`/`revoke` stubbed (writes).
- [x] `beneficiariesRepository` → `LiveBeneficiariesRepository`, table `beneficiaries` (0005). `recentPayees`/
      `fetchAll` live. `add`/`update`/`remove`/`setFavourite` stubbed (writes).

**Batch 3 Notes (2026-06-01):** build **SUCCEEDED** (FinVault scheme, Debug, iPhone 17 Pro sim).
- **The ⚠️ enum warnings were false alarms — NO custom mappers needed.** All four tables' DB enum labels
  already equal the Swift rawValues (lowercase): `card_network` (visa/mastercard/rupay/amex),
  `card_gradient_hint` (teal/cobalt/graphite/rose), `txn_direction` (credit/debit),
  `mandate_frequency` (monthly/quarterly/annually), `mandate_status` (active/revoked). Decoded as
  `String` → `Enum(rawValue:)`, `compactMap` to drop unknowns. (Contrast Batch 2's `asset_class`,
  which genuinely diverged.) Lesson: check the migration enum vs the Swift rawValue before assuming a mapper.
- **Bare dates again:** cards `due_date` (nullable), mandates `start_date` (not-null) + `end_date` (nullable)
  are bare `date` → decoded as `String?`/`String` → `DateOnly.parse`. `created_at`/`ts` are timestamptz → `Date`
  (decoder fractional-seconds fix from Batch 2 covers them).
- **Nullable `bill_id` vs non-optional domain `billID`:** mandates `bill_id` `set null`s when its saved_bill
  is deleted; domain `AutopayMandate.billID` is non-optional. Decode as `UUID?`, substitute `?? UUID()` —
  the mandate stays renderable via its denormalised `biller_name`/`biller_icon`. Don't drop the row.
- **Cards two stubs are by-design, not laziness:** PAN is *never* stored (only `encrypted_pan_ref` → KMS), so
  `fetchPAN` must be a server-side decrypt (Edge Function, S8). And there is **no card↔transaction FK** in the
  schema, so `recentTransactions(cardID:)` returns `[]` until a `card_transactions` view/function exists.
- **Soft-delete filter:** cards + transactions carry `deleted_at`; every read adds `deleted_at=is.null` so
  soft-deleted rows never surface (matches the partial indexes in 0002/0003).
- **Not yet verified against seeded data** (no `supabase start` this session) — compiles + wired only.

### Batch 4 — remaining reads ✅ DONE (2026-06-01)
- [x] `offersRepository` → `LiveOffersRepository`, table `offers` (0006). `activeOffers(limit:)` live
      (public read, `is_active=eq.true`, `order=created_at.desc` + `limit`).
- [x] `statementsRepository` → `LiveStatementsRepository`, table `statements` (0007). `fetchStatements(for:)`
      live (row read only). PDF signed-URL via Storage is a separate Edge-Function step (not wired).

**Batch 4 Notes (2026-06-01):** build **SUCCEEDED** (FinVault scheme, Debug, iPhone 17 Pro sim).
- **Offers needed an `OfferRow` DTO** — the only Batch-4 surprise. DB column is `deeplink` (no underscore),
  so `convertFromSnakeCase` leaves it `deeplink` and it never bridges to the domain `deepLink`. Decode via
  DTO prop `deeplink: String` → `Offer.DeepLink(rawValue:)`. The `offer_deeplink` enum labels
  (`wealth/transactions/accounts/profile`) equal the domain rawValues exactly — no value mapper. `cta_title`
  → `ctaTitle` bridges fine. `compactMap` drops any future unknown deeplink.
- **Offers RLS does the date gating:** the public SELECT policy already filters `is_active` + the `ends_at`
  window server-side (0009). Query still passes `is_active=eq.true` for the index + clarity; `ends_at` is not
  filtered client-side (PostgREST can't reference `now()` in a filter value) — left to RLS.
- **Statements:** straight DTO. `closing_balance_minor` (paise) → `Money(amount:/100, currencyCode:)`;
  `period_start`/`period_end` are bare `date` → `String` → `DateOnly.parse` (drop row if either fails);
  `is_pdf_available` is a generated bool → decodes directly. Read filters `owner_id=eq.<id>` + `deleted_at=is.null`,
  `order=period_end.desc`.
- **`statements` table is NOT seeded** (0 rows) → live `fetchStatements` returns `[]` against every persona
  until an S8 aggregate job + Storage bucket populate it. Code is correct & ready; data isn't (same shape as
  Batch 2's empty `portfolio_snapshots`/`holding_price_history`).
- **Zero repos remain on the old `apiClient` path.** All 15 `Live*Repository` reads now go through `SupabaseREST`.
  `PaymentsEndpoint.activeOffers` / `CardsEndpoint.statements` endpoint defs are now dead for the Live path
  (Mock fallback doesn't use them) — leave them; harmless.
- **Not yet verified against seeded data** (no `supabase start` this session) — compiles + wired only. Runtime
  read-check vs a seeded persona is still the open item carried since Batch 1.

### Writes — ✅ DONE (2026-06-02) — direct-REST tier

Two tiers — **do not send ledger/transfer writes through direct PostgREST**; they need an Edge Function
for atomicity + audit + idempotency (see § Cross-cutting + S8). The direct-REST-safe tier is now done.

**Writes Notes (2026-06-02):** build **SUCCEEDED** (FinVault scheme, Debug, iPhone 17 Pro sim).
- **`SupabaseREST` write surface:** added `insert(into:_:upsert:)`, `update(_:set:match:)`,
  `delete(from:match:)`, a `.convertToSnakeCase` encoder mirroring the decoder, a private `send(...)`
  (shared 2xx/error mapping), and `applyAuthHeaders(to:)` (refactored `select`'s header block out so
  reads + writes share it). `Prefer: return=minimal`; upsert adds `resolution=merge-duplicates`.
- **`currentUserID()` — the key unlock.** Inserts must set `user_id` to pass the owner `WITH CHECK` RLS
  policy, and the schema gives those columns **no `auth.uid()` default**. Rather than add a migration
  (would need a `db push`), `currentUserID()` base64url-decodes the JWT `sub` claim from the access token.
  Used by every INSERT that owns a `user_id`/`user_id`-PK column (goals, mandates, beneficiaries,
  addresses, payment_preferences). UPDATE/DELETE match by `id` and let RLS scope — no user_id needed.
- **Two null-handling gotchas (synthesized `Encodable` omits nil via `encodeIfPresent`):**
  1. `sips.updateStatus` → un-cancelling must send `cancelled_on: null` (not omit) or `sips_cancelled_chk`
     fails. Wrote a custom `encode(to:)` that force-encodes the optional.
  2. `beneficiaries.update` + `addresses.upsert` → editing away a VPA/bank/line2 must `null` the column,
     not leave the stale value. Same custom-encode trick on the update DTOs. **Insert** DTOs keep the
     synthesized behavior (omitting nil nullables is correct for a fresh row).
- **Money write-side:** added `Money.minorUnits` (`Data/Networking/MoneyMinor.swift`) — round-half-up at
  scale 0, the inverse of the `Decimal(minor)/100` read decode. Reuse it for every `*_minor` write.
- **Bare dates:** added `DateOnly.format(_:)` (UTC `yyyy-MM-dd`) — write-side inverse of `DateOnly.parse`.
- **Upsert chosen over insert-vs-update branching** for goals/addresses/payment_prefs: one POST with
  `resolution=merge-duplicates` resolves on the PK (`id`, or `user_id` for payment_prefs).
- **Goals M:N links:** `upsert` re-syncs `financial_goal_holdings` (delete-all-for-goal, then bulk
  insert the current set — PostgREST accepts a JSON array body). `delete` relies on the FK
  `ON DELETE CASCADE` to drop links.
- **`addresses` one-primary index:** `addresses_one_primary_per_user` is partial-unique on `is_primary`.
  Both `setPrimary` and `upsert(isPrimary:true)` first clear other primaries (`is_primary=eq.true` +
  `id=neq.<self>`) so the write can't collide.
- **`mandates.create`** generates the `id` client-side (so it returns the new `AutopayMandate` without a
  round-trip); `bill_id` FK must reference an existing `saved_bills` row (domain guarantees it).
- **Cached* decorators unchanged** — they already forward writes + `cache.clear(...)`; only `Live*` changed,
  so `AppContainer` needed no edits.
- **Profile:** `updateProfile` deliberately excludes `kyc_status` + masked PAN/Aadhaar (server/KYC-owned).
- **✅ Runtime-verified (2026-06-04)** against the live remote as a seeded persona, RLS enforced —
  INSERT/UPDATE/DELETE round-trips + cross-user isolation all green. See § "Verify — ✅ DONE" below.

~~**Step 1 — extend `SupabaseREST` with three write methods**~~ (`Data/Networking/SupabaseREST.swift`):
- `insert<Body: Encodable>(into:_ body:) async throws` — POST `/rest/v1/<table>`, header
  `Prefer: return=minimal` (or `return=representation` if the caller needs the row back).
- `update<Body: Encodable>(_ table:, set body:, match query:) async throws` — PATCH with PostgREST filters
  in the query string (e.g. `id=eq.<uuid>`). RLS scopes to owner; still pass an explicit `id`/`user_id` filter.
- `delete(from:match:) async throws` — DELETE with filters.
- Add an **encoder** mirroring the decoder: `keyEncodingStrategy = .convertToSnakeCase`, ISO8601 dates.
  Reuse the same `apikey` + `Authorization` header logic as `select`. Same 2xx/error mapping.
- Encode bodies as small per-call `Encodable` structs (NOT the domain entity) so you control snake_case
  column names, **minor-unit money** (`Decimal * 100 → Int`), bare-`date` strings, and **enum dbValues**
  (reuse the `dbValue(for:)` helpers already in the holdings repo for `asset_class`; most other enums map 1:1).

~~**Step 2 — unstub the direct-REST-safe writes**~~ ✅ ALL DONE (owner RLS policies exist, 0009):
- [x] `notifications.markRead(id:)` / `markAllRead()` → UPDATE `is_read=true`.
- [x] `sips.updateStatus(...)` → UPDATE `status` (+ `cancelled_on`, force-null when un-cancelling).
- [x] `financial_goals` `upsert` (PostgREST upsert on PK + M:N link re-sync) + `delete` (FK cascade).
- [x] `mandates.create` (INSERT, client-gen id) / `revoke` (UPDATE `status='revoked'`).
- [x] `beneficiaries.add` (INSERT) / `update` (PATCH, force-null nullables) / `remove` (DELETE) / `setFavourite` (PATCH).
- [x] `addresses` upsert/delete/setPrimary (primary-uniqueness handled); `profiles` profile-edit + payment-prefs upsert.

**Step 3 — leave for Edge Functions (S8), still stubbed with the existing TODO note:**
- `accounts.applyTransfer` + `transactions.append` — ledger writes need an atomic debit/credit + 2 txn rows
  + 1 `audit_event` + idempotency key. NEVER a client-direct insert.
- `cards.fetchPAN` — server-side KMS decrypt.
- Anything writing `audit_events` (service_role only — no client INSERT policy).

**Verify — ✅ DONE (2026-06-04, live remote `ooewiyxjbpjhmvedauut`).** No `supabase start` needed —
verified against the pushed remote via GoTrue + PostgREST (the exact path the app's `SupabaseAuthSession`
+ `SupabaseREST` take), as Ajay persona (`ajay.test@finvault.app` / `Password123!`), RLS enforced (anon
publishable key, not service_role):
- **Sign-in** → 200, JWT `sub` = `…0001`.
- **READ** `accounts` → 3 rows, ₹6.55L total (matches seed); `notifications` → 6 rows, 4 unread.
- **UPDATE** `notifications.is_read` (mark-read) → 204 → re-fetch confirms persisted → restored to original.
- **INSERT** `beneficiaries` (owner `WITH CHECK` + explicit `user_id`, the `currentUserID()` path) → 201 →
  re-fetch confirms row → **DELETE** → 204 → re-fetch 0 rows (seed left clean).
- **Cross-user RLS isolation:** Ajay PATCH of a Shalini-owned notification → 200 / **0 rows affected**
  (RLS scopes the update to owner; no leak). Confirms the owner policies in 0009 hold on the write path.
- Gotcha for future REST probes: `beneficiaries` display column is **`display_name`**, not `name`
  (a `name` guess returns `PGRST204`). App DTO already uses `display_name` — harness-only footgun.

### Leftover reads Notes (2026-06-03) — finished the last 4 table-backed stubs

build **SUCCEEDED** (FinVault scheme, Debug, iPhone 17 Pro sim). One chunk, 4 files + 1 AppContainer line.
- **`accounts.balanceHistory`** — `balance_history` read, `order=as_of_date.desc` + `limit=days`, then
  `Array(...reversed())` for chronological asc. `as_of_date` is a bare `date` → `BalanceRow.asOfDate:String`
  → `DateOnly.parse`. New private `BalanceRow` + `point(from:)` helper.
- **`accounts.netWorthHistory`** — no RPC/view: read all of the user's `balance_history` rows (RLS-scoped),
  group by `as_of_date`, sum `balance_minor` across accounts, emit one `BalancePoint`/day, `suffix(days)`.
  Seeded volume is tiny (≤90 days × few accounts) so reading all is fine; add a `?as_of_date=gte.<date>`
  filter only if volume grows. Mixed-currency aggregation is out of scope — uses the day's first row currency.
- **`billers.savedBills`** — `saved_bills` read (RLS owner-scoped), `order=due_date.asc`. New `SavedBillRow`
  DTO: `biller_name` denormalized, `due_date` bare-date `String?`, `amount_due_minor` nullable paise.
  Domain `SavedBill` requires non-optional `dueDate`+`amountDue` → `compactMap` drops rows with no parseable
  due date; null amount defaults to 0. `fetchBill` stays stubbed (external BBPS → Edge Function).
- **`holdings.linkedSIPs`** — injected `SIPsRepositorying` into `LiveHoldingsRepository` (init now
  `(rest:sips:)`), `fetchDetail` runs `priceHistory` + `linkedSIPs` as `async let` in parallel, filters
  `sips.fetchAll()` by `linkedHoldingID`. Reuses the (cached) SIP→domain mapping instead of duplicating it —
  same "composed repo" pattern as `LivePortfolioRepository`. AppContainer change = 1 line (pass `sipsRepository`).
- **Not yet runtime-verified** vs seeded data (no `supabase start` this session) — compiles + wired only.
  `balance_history` / `saved_bills` / `sips.linked_holding_id` are all confirmed seeded (11 / 13 / 3 refs in
  `seed.sql`), so a live read-check should return rows for a seeded persona.

### Out of scope (mock-only, no DB table / no Live repo)
`auditLogRepository`, `paymentsRepository`, `operatorsRepository`, `trainsRepository`,
`flightsRepository`, `bookingsRepository` — leave as Mock.

### Per-session checklist
1. Pick one batch (3–4 repos). Don't mix batches.
2. For each repo: rewrite Live repo → build → rewire AppContainer → build.
3. Verify against seeded data: `supabase start`, confirm rows return for a seeded persona.
4. Commit per batch: `refactor(data): migrate batch <N> repos to SupabaseREST`.
5. Update the checkboxes above + note any enum/DTO surprises inline.

---

## Cross-cutting reminders

- **Money math:** always integer minor units (paise). Never floats. Display layer formats with `NumberFormatter.currency` locale `en_IN`.
- **Idempotency:** every mutating Edge Function requires `Idempotency-Key` header (UUID generated client-side, retried on network error). Server stores in `idempotency_keys (key, user_id, response_body, expires_at)` with 24h TTL.
- **Audit:** every state change writes to `audit_events` (action, target_id, old_value, new_value, ip, device_id, ts). Async via DB trigger or Edge Function.
- **Time:** server is source of truth. Always `now()` in Postgres, `Date()` from server response on client. Never trust client clocks for financial timestamps.
- **Migrations:** never edit a committed migration; always add a new one. Use `supabase db diff --use-migra` to generate new migration from local changes.
- **Secrets:** anon key OK in app (RLS protects); service_role key NEVER in app, only Edge Functions + CI.
- **Testing:** add an integration test target that runs against a local `supabase start` instance — prevents prod-only bugs.

---

## How to use this file across sessions

1. Open this file at the start of every session.
2. Pick the next unchecked session (S1, S2, ...).
3. At session end:
   - Mark the items you completed `[x]`.
   - Add a 2–3 line **Notes** sub-bullet under that session capturing anything surprising (e.g. "Supabase free tier limits Realtime to 200 concurrent — fine for now").
   - Commit `BACKEND_TODO.md` with conventional commit: `chore(backend): complete S<N> — <summary>`.
4. If a session balloons, split into S<N>a / S<N>b — don't bundle.
5. Strategy doc for the why behind any decision: `~/.claude/plans/the-app-we-have-woolly-blossom.md`.
