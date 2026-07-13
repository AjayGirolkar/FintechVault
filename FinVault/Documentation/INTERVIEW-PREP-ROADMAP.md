---
title: Interview Prep — Session Roadmap
companion: INTERVIEW-PREP-iOS-Architecture.md
status: active
last-updated: 2026-06-09
---

# Interview Prep — Remaining Work Roadmap

Companion to [`INTERVIEW-PREP-iOS-Architecture.md`](./INTERVIEW-PREP-iOS-Architecture.md). Each session below is **self-contained** — open a fresh chat, paste the "Start prompt", I read only the listed files, produce one deliverable, hand off. Sized for Pro-plan token budget (~30–60K each).

## How to start any session
1. New chat (don't carry context — saves tokens).
2. Paste the session's **Start prompt** verbatim.
3. I read only the **Read** files, produce the **Deliverable**, append a TODO if unfinished.

## Priority order (do top-down — highest interview ROI first)

| # | Session | Type | Est. tokens | Status |
|---|---------|------|-------------|--------|
| 1 | Security deep dive (code-level) | Doc | ~45K | ✅ → `Documentation/INTERVIEW-security-deep.md` |
| 2 | System-design reps (5 prompts) | Drill | ~50K | ✅ → `Documentation/INTERVIEW-systemdesign-reps.md` |
| 3 | Concurrency + Swift internals | Doc | ~40K | ✅ → `Documentation/INTERVIEW-concurrency-deep.md` |
| 4 | Offline store design (SwiftData) | Design+code | ~55K | ✅ → `Documentation/INTERVIEW-offline-store.md` |
| 5 | Networking hardening (refresh/retry/pagination) | Doc | ~40K | ✅ → `Documentation/INTERVIEW-networking-deep.md` |
| 6 | Behavioral / leadership STAR | Doc | ~30K | ✅ → `Documentation/INTERVIEW-behavioral-STAR.md` |
| 7 | Performance & Instruments | Doc | ~35K | ✅ → `Documentation/INTERVIEW-performance.md` |
| 8 | Mock interview (full loop) | Drill | ~50K | ⬜ |

## Architect-tier additions (org-scale gaps — 2026-06-21)

These close the "senior → architect" gap: org/build/operate concerns, not app internals.

| # | Session | Type | Status |
|---|---------|------|--------|
| 9 | Modularization & build-time scaling | Doc | ✅ → `Documentation/INTERVIEW-modularization.md` |
| 10 | CI/CD & release engineering | Doc | ✅ → `Documentation/INTERVIEW-cicd-release.md` |
| 11 | Production observability & rollout (crash, flags, kill-switch) | Doc | ✅ → `Documentation/INTERVIEW-observability-rollout.md` |
| 12 | App lifecycle, background tasks & push | Doc | ✅ → `Documentation/INTERVIEW-lifecycle-background.md` |
| 13 | Combine & UIKit interop (breadth) | Doc | ✅ → `Documentation/INTERVIEW-combine-uikit-interop.md` |
| 14 | Accessibility & localization | Doc | ✅ → `Documentation/INTERVIEW-accessibility-l10n.md` |
| 8 | Mock interview (full loop) — **do this last, after all docs** | Drill | ⬜ |

---

## Session 1 — Security deep dive (code-level)
**Goal:** turn Part 4 🟡 items into whiteboard-ready code you can write from memory.
- **Read:** `Data/Security/VaultBiometricAuthenticator.swift`, `Data/Security/SecurityKitError+VaultError.swift`, `Documentation/07-Security/*.md`, `DI/AppContainer.swift:81-99`
- **Deliverable:** `07-Security/INTERVIEW-security-deep.md` with from-memory snippets for: Keychain `SecAccessControl` + `.biometryCurrentSet`; CryptoKit `AES.GCM` seal/open + key rotation; cert-pinning `URLSessionDelegate` SPKI check + backup pin; App Attest full handshake (keygen→attest→assert→server verify).
- **Done when:** each has a ≤20-line snippet + "why" + one gotcha.
- **Start prompt:** "Read FinVault security files + 07-Security docs. Build INTERVIEW-security-deep.md: whiteboard-ready code for Keychain ACL, CryptoKit AES.GCM + rotation, cert pinning delegate, App Attest handshake. Each ≤20 lines + why + gotcha. Heredoc (Write crashes)."

## Session 2 — System-design reps
**Goal:** run 5 prompts through the Part 3 framework until it's reflex.
- **Read:** `INTERVIEW-PREP-iOS-Architecture.md` Part 3 only.
- **Prompts:** (a) chat/messaging, (b) social feed w/ pagination, (c) offline-sync notes, (d) payments/wallet, (e) large file upload+resume.
- **Deliverable:** `INTERVIEW-systemdesign-reps.md` — each prompt answered in the 8-step framework w/ a Mermaid diagram + trade-offs + "v1 vs later".
- **Done when:** 5 worked answers, each ≤1 page.
- **Start prompt:** "Read Part 3 of interview doc. Run these 5 system-design prompts through the 8-step framework, each with Mermaid + trade-offs: chat, feed, offline-sync, payments, file-upload. Heredoc."

## Session 3 — Concurrency + Swift internals
**Goal:** close the depth gap below "I use actors".
- **Read:** `Data/Networking/SupabaseREST.swift`, `Data/Cache/CacheStore` + one `Cached*Repository.swift`.
- **Deliverable:** `INTERVIEW-concurrency-deep.md`: actor reentrancy & data-race proofs, `Sendable` checking, `@MainActor` hops, Task cancellation/priority, async let vs TaskGroup, structured vs unstructured, GCD→async migration. ARC: retain cycles, `weak/unowned`, capture lists, closure escaping.
- **Done when:** each topic has a FinVault example + a trick-question answer.
- **Start prompt:** "Read SupabaseREST + a Cached repo. Build INTERVIEW-concurrency-deep.md: actor reentrancy, Sendable, MainActor hops, cancellation, TaskGroup vs async let, ARC/retain cycles. FinVault example each + trick-Q. Heredoc."

## Session 4 — Offline store design (biggest gap)
**Goal:** design + prototype the durable offline layer the app lacks (currently memory cache only).
- **Read:** `Data/Cache/CacheStore`, `Data/Cache/CachedTransactionsRepository.swift`, `Domain/Repositories/TransactionsRepository.swift`.
- **Deliverable:** design doc + a `SwiftDataTransactionsStore` sketch: schema, write-through, TTL/invalidation, conflict resolution (server-authoritative), sync-on-reconnect. Mermaid of read/write/sync paths.
- **Done when:** design doc + compilable store sketch (or clearly-marked pseudocode).
- **Start prompt:** "Read CacheStore + CachedTransactionsRepository + TransactionsRepository protocol. Design a durable SwiftData offline store behind the same protocol: schema, write-through, invalidation, conflict resolution, reconnect sync. Doc + code sketch. Heredoc."

## Session 5 — Networking hardening
**Goal:** Part 5 🟡 items as real code.
- **Read:** `SupabaseREST.swift`, `Data/Networking/SupabaseAuthSession.swift`.
- **Deliverable:** `08-Networking/INTERVIEW-networking-deep.md`: single-flight token refresh around `accessTokenProvider`; exponential backoff+jitter retry (idempotent-only); keyset pagination on transactions; `Retry-After` handling; request cancellation.
- **Done when:** each pattern has a snippet + "when NOT to use it".
- **Start prompt:** "Read SupabaseREST + SupabaseAuthSession. Build INTERVIEW-networking-deep.md: single-flight token refresh, backoff+jitter retry (idempotent-only), keyset pagination, Retry-After. Snippet + anti-pattern each. Heredoc."

## Session 6 — Behavioral / leadership (STAR)
**Goal:** 6–8 polished STAR stories for a senior/lead loop.
- **Read:** `AboutMe.md` (career profile), `README.md`, `Progress.md`, git log.
- **Deliverable:** `INTERVIEW-behavioral-STAR.md`: stories for — hard backend migration (Live/Mock incremental), a security call, enforcing team conventions, a disagreement, mentoring, a failure+recovery, scope-cut decision. Each in STAR (Situation/Task/Action/Result), ≤200 words.
- **Done when:** 6+ stories, each tied to a real FinVault/career fact.
- **Start prompt:** "Read AboutMe.md + README + git log. Build INTERVIEW-behavioral-STAR.md: 6–8 STAR stories for senior iOS loop (migration, security call, conventions, conflict, mentoring, failure, scope-cut). ≤200 words each. Heredoc."

## Session 7 — Performance & Instruments
**Goal:** the perf vocabulary architects are expected to have.
- **Read:** none required (study doc) — optionally scan a heavy view in `Features/WealthTab/`.
- **Deliverable:** `INTERVIEW-performance.md`: Time Profiler / Allocations / Leaks workflow; launch-time optimization; SwiftUI hitches/diffing/`@Observable` wins; image decode/downsampling; list virtualization; main-thread hygiene.
- **Done when:** each has "symptom → tool → fix".
- **Start prompt:** "Build INTERVIEW-performance.md: Instruments workflow (Time Profiler/Allocations/Leaks), launch optimization, SwiftUI hitch debugging, image downsampling, main-thread hygiene. Symptom→tool→fix each. Heredoc."

## Session 8 — Mock interview (full loop)
**Goal:** pressure-test everything.
- **Read:** the whole `INTERVIEW-PREP-iOS-Architecture.md` index (skim).
- **Deliverable:** live Q&A — I ask architecture + system-design + security + behavioral questions, grade answers, log weak spots to a `INTERVIEW-gaps.md`.
- **Done when:** gaps file lists what to re-drill.
- **Start prompt:** "Mock senior iOS interview. Ask me architecture, 1 system-design, security, 2 behavioral. Grade each, push weak spots to INTERVIEW-gaps.md. Use /interview-prep skill if helpful."

---

## Token-saving rules (apply every session)
- One session = one deliverable. Don't bundle.
- I read **only** the listed files — don't ask me to "re-read the project".
- If a session overruns, I append a `## TODO next` and we resume there.
- Reuse the main doc as context cache — reference it, don't regenerate it.
- Use the `/interview-prep` and `/iOSSeniorHelp` skills where noted — they carry context cheaply.

## Progress log
- 2026-06-08 — main doc `INTERVIEW-PREP-iOS-Architecture.md` shipped (Parts 0–9). Roadmap created. Sessions 1–8 pending.
- 2026-06-08 — Session 1 ✅ `INTERVIEW-security-deep.md` (Keychain ACL, AES.GCM, cert pinning, App Attest).
- 2026-06-09 — Session 2 ✅ `INTERVIEW-systemdesign-reps.md` — 5 reps (chat, feed, offline-sync, payments, file-upload) through 8-step framework, each w/ Mermaid + v1/later.
- 2026-06-09 — Session 3 ✅ `INTERVIEW-concurrency-deep.md` — actor reentrancy (SupabaseREST reentrant vs CacheStore atomic), Sendable, MainActor hops, cancellation, async let vs TaskGroup, structured/unstructured, GCD→async, ARC/retain cycles. FinVault example + trick-Q each.
- 2026-06-09 — Session 5 ✅ `INTERVIEW-networking-deep.md` — single-flight refresh (actor-reentrancy sign-out bug in `SupabaseAuthSession`), backoff+jitter (idempotent-only), keyset pagination, `Retry-After` (clamp), cancellation. Each: snippet + Why + "when NOT to use it".
- 2026-06-09 — Session 4 ✅ `INTERVIEW-offline-store.md` — durable SwiftData store behind `TransactionsRepositorying`: `StoredTransaction` @Model + sync metadata, read-through w/ per-account TTL, server-authoritative reconcile (upsert + bounded tombstone), reconnect sync, 3 Mermaid paths, 7 gotchas, 60-sec verbal. Reframed premise: existing `CacheStore` already SwiftData but opaque-blob KV (gap = granularity, not durability). Remaining: Session 6 (Behavioral STAR), 7 (Performance), 8 (Mock).
- 2026-06-09 — Session 7 ✅ `INTERVIEW-performance.md` — perf budget (16.6/8.3 ms, <400 ms launch); Instruments 4 (Time Profiler/Allocations/Leaks/Hitches+SwiftUI) + os_signpost; launch phases (pre-main vs first-frame); SwiftUI hitches (`@Observable` per-property tracking, stable ForEach id, move filter/sort out of `body`); image downsampling (ImageIO); list virtualization; main-thread hygiene; leak vs abandoned vs cache. Each symptom→tool→fix, grounded in `WealthRootView`/`HoldingDetailView`/`SIPsListView`. Remaining: Session 6 (Behavioral STAR), 8 (Mock).
- 2026-06-21 — Architect-tier batch ✅ 6 docs (Sessions 9–14): `INTERVIEW-modularization.md` (SPM graph, FinVaultDomain/DesignSystem/Security/Networking split, boundary enforcement SPM-vs-lint, internal SDK API, iOSKit pin gotcha), `INTERVIEW-cicd-release.md` (PR CI w/ CODE_SIGNING_ALLOWED=NO, fastlane match signing, Secrets.xcconfig flow, phased rollout vs config rollback), `INTERVIEW-observability-rollout.md` (MetricKit-first crash, OSLog privacy redaction, feature-flag/kill-switch behind Edge Fn, deploy≠release), `INTERVIEW-lifecycle-background.md` (scenePhase privacy shield, BGTaskScheduler/expirationHandler, background URLSession, APNs+device_tokens, push carries no money data), `INTERVIEW-combine-uikit-interop.md` (Combine vs async, switchToLatest, weak-self trap, UIViewControllerRepresentable+Coordinator bridge), `INTERVIEW-accessibility-l10n.md` (VoiceOver money, Dynamic Type FinTypography fix, String Catalog, RTL/currency traps). Each: FinVault-grounded + rapid-fire Q&A + "what interviewer tests". Remaining: Session 8 (Mock — do last).
- 2026-06-09 — Session 6 ✅ `INTERVIEW-behavioral-STAR.md` — 8 STAR stories ≤200 words: (1) incremental Supabase migration (protocol-swapped, zero-downtime), (2) `.biometryCurrentSet` security call w/ trade-off, (3) conventions-as-skills (token gate + typed `VaultError`), (4) Firebase/Razorpay→Apple-only reversal, (5) mentoring-via-tooling, (6) committed-secrets failure+recovery, (7) App Attest server-stub scope-cut, (8) iOSKit package extraction. Plus question→story map + delivery/practice checklist. Stories 4–5 lean career (TIAA/HSBC) — personalize. Remaining: Session 8 (Mock).
