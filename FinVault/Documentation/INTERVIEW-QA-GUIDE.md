---
status: stable
last-updated: 2026-06-22
covers: feat/smart-insights-offline
audience: iOS Architect / Senior interview prep
---

# FinVault — iOS Architect Interview Q&A Guide

Single entry point for interview prep. Every other `INTERVIEW-*.md` and `Documentation/NN-*` doc is **prose / deep-dive**. This file is the only **Q&A** doc — read it first, follow the deep-dive links when an answer is not enough.

> How to use: skim the **Coverage Matrix**, drill the Q&A for your target topic, click the **Deep dive** / **Code** links to read the long-form rationale and the real source in this repo. Gaps that have no code yet are tracked at the bottom in **Feature TODO**.

---

## Coverage Matrix

| # | Interview topic | Q&A below | Deep-dive doc | Real code in repo | State |
|---|---|---|---|---|---|
| 1 | Security (Keychain, CryptoKit, pinning, biometrics, App Attest, threat model) | [§1](#1-security) | [07-Security/](./07-Security/), [INTERVIEW-security-deep.md](./INTERVIEW-security-deep.md), [threat-model.md](./threat-model.md) | [Data/Security/](../FinVault/Data/Security/) | ✅ strong |
| 2 | Networking (URLSession, async/await, pinning, retry, pagination, cancellation) | [§2](#2-networking) | [08-Networking/](./08-Networking/), [INTERVIEW-networking-deep.md](./INTERVIEW-networking-deep.md) | [Data/Networking/](../FinVault/Data/Networking/) | ✅ strong |
| 3 | Databases & persistence (SwiftData, Core Data, SQLite, Realm, UserDefaults, files, Keychain) | [§3](#3-databases--persistence) | [06-Data-Layer/06-persistence-options.md](./06-Data-Layer/06-persistence-options.md), [05-offline-store.md](./06-Data-Layer/05-offline-store.md), [INTERVIEW-offline-store.md](./INTERVIEW-offline-store.md) | [SwiftDataTransactionsStore.swift](../FinVault/Data/Persistence/SwiftDataTransactionsStore.swift), [Data/Cache/](../FinVault/Data/Cache/) | ✅ strong |
| 4 | SwiftUI & Observation (`@Observable`, iOS 17+, navigation, environment) | [§4](#4-swiftui--observation) | [04-SwiftUI/](./04-SwiftUI/), [INTERVIEW-combine-uikit-interop.md](./INTERVIEW-combine-uikit-interop.md) | [Features/](../FinVault/Features/), [DesignSystem/](../FinVault/DesignSystem/) | ✅ strong |
| 5 | Concurrency (async/await, actors, MainActor, Task, cancellation, Combine interop) | [§5](#5-concurrency) | [03-Concurrency/](./03-Concurrency/), [INTERVIEW-concurrency-deep.md](./INTERVIEW-concurrency-deep.md) | [SecureStoreActor.swift](../FinVault/Data/Persistence/SecureStoreActor.swift) | ✅ strong |
| 6 | Architecture (Clean, MVVM+Coordinator, DI, modularization) | [§6](#6-architecture--di) | [01-Architecture/](./01-Architecture/), [INTERVIEW-modularization.md](./INTERVIEW-modularization.md), [decisions/](./decisions/) | [DI/AppContainer.swift](../FinVault/DI/AppContainer.swift) | ✅ strong |
| 7 | List performance, infinite scroll, prefetch, background fetch | [§7](#7-infinite-scroll-list-performance--background-fetch) | [11-Features/06-infinite-scroll.md](./11-Features/06-infinite-scroll.md), [INTERVIEW-performance.md](./INTERVIEW-performance.md) | [PaginatedList.swift](../FinVault/Features/Common/PaginatedList.swift) | ✅ built (wiring pending) |
| 8 | File downloads: multipart, resume, pause, background URLSession | [§8](#8-file-downloads--multipart-resume-pause-background) | [08-Networking/04-background-downloads.md](./08-Networking/04-background-downloads.md) | [BackgroundDownloadManager.swift](../FinVault/Data/Networking/BackgroundDownloadManager.swift) | ✅ built |
| 9 | Lifecycle & background tasks | [§9](#9-cross-cutting-quick-qa) | [INTERVIEW-lifecycle-background.md](./INTERVIEW-lifecycle-background.md) | [App/](../FinVault/App/) | ✅ |
| 10 | Observability / logging / MetricKit | [§9](#9-cross-cutting-quick-qa) | [10-Observability/](./10-Observability/), [INTERVIEW-observability-rollout.md](./INTERVIEW-observability-rollout.md) | [Shared/Observability/](../FinVault/Shared/Observability/), [Shared/Logging/](../FinVault/Shared/Logging/) | ✅ |
| 11 | Testing | [§9](#9-cross-cutting-quick-qa) | [09-Testing/](./09-Testing/) | test targets | ✅ |
| 12 | Accessibility & localization | [§9](#9-cross-cutting-quick-qa) | [INTERVIEW-accessibility-l10n.md](./INTERVIEW-accessibility-l10n.md) | [FinComponents.swift](../FinVault/DesignSystem/FinComponents.swift) (VoiceOver labels) | ⚠️ baseline done |
| 13 | CI/CD & release | [§9](#9-cross-cutting-quick-qa) | [INTERVIEW-cicd-release.md](./INTERVIEW-cicd-release.md) | [fastlane/](../../fastlane/), [.github/](../../.github/) | ✅ |
| 14 | System design reps | [§10](#10-system-design-reps) | [INTERVIEW-systemdesign-reps.md](./INTERVIEW-systemdesign-reps.md) | — | ✅ |
| 15 | Behavioral / STAR | — | [INTERVIEW-behavioral-STAR.md](./INTERVIEW-behavioral-STAR.md) | — | ✅ |

Legend: ✅ doc + code · ⚠️ partial (see notes) · ❌ no code yet (Feature TODO).

---

## 1. Security

**Q1.1 — Where do you store an auth token on iOS, and why not `UserDefaults`?**
Keychain. `UserDefaults` is a plist in the app sandbox — unencrypted at rest beyond file protection, included in backups, readable on a jailbroken/forensic dump. Keychain items are hardware-encrypted, gated by `kSecAttrAccessible*` and optionally Secure Enclave / biometrics. In FinVault tokens live behind the Keychain wrapper. **Deep dive:** [07-Security/01-keychain.md](./07-Security/01-keychain.md).

**Q1.2 — Pick a `kSecAttrAccessible` value for a banking session token. Defend it.**
`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`. `WhenUnlocked` → not readable while locked (limits background/lock-screen exposure). `ThisDeviceOnly` → never migrates to a new device via encrypted backup, so a restored backup can't resurrect a live session. Use `AfterFirstUnlock` only when a background task must read the item before the user unlocks.

**Q1.3 — Symmetric vs asymmetric crypto, and what does CryptoKit give you?**
Symmetric (AES-GCM) = one shared key, fast, for bulk data at rest. Asymmetric (P-256 / Curve25519) = keypair, for signing/key-agreement/identity. CryptoKit gives `AES.GCM`, `SymmetricKey`, `P256`, HKDF, and Secure Enclave-backed keys (`SecureEnclave.P256`) whose private key never leaves the chip. **Deep dive:** [07-Security/04-cryptokit.md](./07-Security/04-cryptokit.md). **Code:** [Data/Security/](../FinVault/Data/Security/).

**Q1.4 — Certificate pinning: leaf vs public-key (SPKI) pinning. Which and why?**
Pin the **SPKI hash of the intermediate/leaf public key**, not the whole cert. Cert-pinning breaks on every renewal; SPKI survives renewal as long as the key is reused, and supports a backup pin for rotation. Validate in `urlSession(_:didReceive challenge:)` by hashing `SecTrustCopyKey` and comparing to a baked-in set. Always ship ≥2 pins (current + next) to avoid bricking the app on rotation. **Deep dive:** [07-Security/05-certificate-pinning.md](./07-Security/05-certificate-pinning.md).

**Q1.5 — Biometrics: what does `LAContext` actually protect, and the spoof?**
`LAContext.evaluatePolicy` returns a Bool — by itself it's just UI; an attacker who controls the process can ignore it. Real protection = bind the secret to biometrics via Keychain ACL (`SecAccessControlCreateWithFlags(.biometryCurrentSet)`), so the item is undecryptable without a live biometric match and is invalidated if the enrolled set changes. Use `.biometryCurrentSet` not `.biometryAny` so adding a new fingerprint/face doesn't silently grant access. **Deep dive:** [07-Security/02-biometrics.md](./07-Security/02-biometrics.md).

**Q1.6 — What is App Attest and what threat does it close?**
DeviceCheck App Attest gives a hardware-backed assertion that requests come from a genuine, unmodified build of your app on real Apple hardware — closes the "scripted client / repackaged app hammering my API" threat. **Deep dive:** [07-Security/03-app-attest.md](./07-Security/03-app-attest.md).

**Q1.7 — Walk a threat model for a banking app.**
STRIDE over the data-flow: Spoofing → App Attest + auth; Tampering → pinning + signed payloads + jailbreak signal; Repudiation → server-side audit log; Information disclosure → Keychain ACL + no PII in logs + file protection; DoS → backoff + rate limits; Elevation → least-privilege RLS on the backend. **Deep dive:** [threat-model.md](./threat-model.md), audit trail in [07-Security/06-audit-log.md](./07-Security/06-audit-log.md).

---

## 2. Networking

**Q2.1 — Modern URLSession request with async/await + typed errors. Shape it.**
`let (data, response) = try await session.data(for: request)` → check `HTTPURLResponse.statusCode` → map non-2xx to a typed `APIError` (decode an error body) → `try decoder.decode(T.self, from: data)`. No completion-handler pyramids, cancellation is automatic via `Task`. **Code:** [Data/Networking/SupabaseREST.swift](../FinVault/Data/Networking/SupabaseREST.swift). **Deep dive:** [08-Networking/03-api-client-endpoints.md](./08-Networking/03-api-client-endpoints.md).

**Q2.2 — How do you express endpoints so they're testable and type-safe?**
An `Endpoint` value (path, method, query, body, decoder) per resource, executed by one client. Decouples *what* from *how*, lets you unit-test request construction and inject a mock transport. **Code:** [Data/Networking/Endpoints/](../FinVault/Data/Networking/Endpoints/).

**Q2.3 — Retry policy for a flaky network. What's safe to retry?**
Only **idempotent** ops (GET/PUT/DELETE, or POST with an idempotency key). Exponential backoff **with jitter** to avoid thundering herd; cap attempts; honor `Retry-After` on 429/503; never retry a non-idempotent POST blindly (double payment). **Deep dive:** [08-Networking/02-retry-policy.md](./08-Networking/02-retry-policy.md), [INTERVIEW-networking-deep.md §2](./INTERVIEW-networking-deep.md).

**Q2.4 — Token refresh under concurrency: 10 requests get 401 at once. Fix?**
Single-flight refresh: first 401 starts the refresh `Task`, the other nine `await` the same task instead of firing nine refreshes. Implemented as an actor holding an optional in-flight `Task<Token, Error>`. **Deep dive:** [INTERVIEW-networking-deep.md §1](./INTERVIEW-networking-deep.md).

**Q2.5 — Paginate a 50k-row transaction feed. Offset vs cursor?**
Keyset / cursor pagination (`WHERE (created_at, id) < (?, ?) ORDER BY … LIMIT n`), not `OFFSET`. Offset re-scans skipped rows (O(n)) and double-shows/skips rows when data shifts under you. Cursor is O(log n) via index and stable. **Deep dive:** [INTERVIEW-networking-deep.md §3](./INTERVIEW-networking-deep.md). This is the data half of [§7](#7-infinite-scroll-list-performance--background-fetch).

**Q2.6 — Cancel an in-flight request when the user leaves the screen.**
Hold the `Task`, call `.cancel()` in `onDisappear`/`deinit`; `URLSession`'s async API throws `CancellationError`. Always check `Task.isCancelled` around expensive work. **Deep dive:** [INTERVIEW-networking-deep.md §5](./INTERVIEW-networking-deep.md).

**Q2.7 — `URLSession` config: `default` vs `ephemeral` vs `background`.**
`default` → disk cache + credential store. `ephemeral` → nothing persisted (use for a privacy/incognito surface). `background` → OS-managed, survives app suspension/termination, **download/upload tasks only**, delivers via delegate — the foundation for [§8 resumable downloads](#8-file-downloads--multipart-resume-pause-background).

---

## 3. Databases & Persistence

> Comparison now also lives in its own doc: [06-Data-Layer/06-persistence-options.md](./06-Data-Layer/06-persistence-options.md). Use this table to answer "which storage would you pick?".

**Q3.1 — Compare the iOS persistence options and when each wins.**

| Option | Model | Query | Encrypted | Best for | Avoid for |
|---|---|---|---|---|---|
| `UserDefaults` | key→plist | none | no | tiny prefs, flags | anything PII / large / relational |
| Keychain | key→blob | none | yes (HW) | tokens, keys, small secrets | bulk data, queries |
| File (Codable→JSON) | your structs | manual | via file protection | small snapshots, caches, fixtures | querying, large mutation |
| SQLite (raw/GRDB) | tables | full SQL | via SQLCipher | max control, heavy queries, migrations | rapid prototyping |
| Core Data | object graph | `NSPredicate`/`NSFetchedResultsController` | store-level | mature apps, complex graphs, UIKit | greenfield SwiftUI-only (verbose) |
| **SwiftData** | `@Model` classes | `#Predicate`/`@Query` | via file protection | iOS 17+ SwiftUI apps, offline durability | iOS <17, very complex legacy migrations |
| Realm (3rd-party) | objects, live | live objects | yes | reactive live results | adds a dependency (FinVault avoids) |

**Deep dive:** [INTERVIEW-offline-store.md](./INTERVIEW-offline-store.md), [06-Data-Layer/05-offline-store.md](./06-Data-Layer/05-offline-store.md).

**Q3.2 — SwiftData vs Core Data — what's actually different?**
SwiftData is a Swift-native layer (often) over the same Core Data engine. Differences: `@Model` macro instead of `.xcdatamodeld`; `ModelContainer`/`ModelContext` instead of `NSPersistentContainer`/`NSManagedObjectContext`; `#Predicate` is type-safe & compile-checked vs stringly `NSPredicate`; `@Query` auto-updates SwiftUI views with no `NSFetchedResultsController`. Trade-off: SwiftData is iOS 17+, younger, fewer escape hatches for gnarly migrations/concurrency.

**Q3.3 — `ModelContext` isn't `Sendable`. How do you use SwiftData safely with concurrency?**
Confine the context to one actor; never pass `ModelContext` or `@Model` objects across an actor boundary — exchange `Sendable` value types instead and map at the edge. FinVault does exactly this: `SwiftDataTransactionsStore` is an `actor` that owns the container/context and only ever returns the `Sendable` `Transaction` struct, mapping to/from `TransactionEntity` inside the actor. **Code:** [SwiftDataTransactionsStore.swift](../FinVault/Data/Persistence/SwiftDataTransactionsStore.swift).

**Q3.4 — Why a `TransactionEntity` separate from the domain `Transaction`?**
Persistence model ≠ domain model. The `@Model` class is a storage detail (mutable, reference type, framework-coupled); the domain `Transaction` is an immutable `Sendable` value type the rest of the app uses. Mapping at the boundary keeps the domain pure and lets you swap the store. **Code:** [TransactionEntity.swift](../FinVault/Data/Persistence/TransactionEntity.swift).

**Q3.5 — `autosaveEnabled = false` — why turn it off?**
Explicit `save()` gives transactional control: batch a sync, save once, and you know exactly when writes hit disk (testability + perf). Autosave fires on unpredictable run-loop boundaries, which fights deterministic tests and large batch imports.

**Q3.6 — Caching layer vs durable store — how does FinVault layer them?**
Decorator pattern: `Cached*Repository` wraps the live repository and serves reads from memory/short-TTL cache, while `OfflineTransactionsRepository` + the SwiftData store provide durable offline reads. The domain only sees a repository protocol — caching/persistence are swappable decorators. **Code:** [Data/Cache/](../FinVault/Data/Cache/), [OfflineTransactionsRepository.swift](../FinVault/Data/Persistence/OfflineTransactionsRepository.swift).

**Q3.7 — Migrations: how do you evolve a SwiftData schema without data loss?**
Lightweight migration when changes are additive/renames (SwiftData infers). For breaking changes use a `SchemaMigrationPlan` with `VersionedSchema` stages and a custom `migrate` closure. Always: version the schema, test migration on a seeded old store in CI, never mutate a shipped `@Model` in place.

---

## 4. SwiftUI & Observation

**Q4.1 — `@Observable` vs `ObservableObject` — what changed in iOS 17?**
`@Observable` macro tracks property access at the **field** level, so a view only re-renders when a property it actually read changes. `ObservableObject` + `@Published` invalidates on **any** published change (whole-object granularity) and forces `class: ObservableObject` ceremony. Net: fewer body invalidations, fewer hitches. **Deep dive:** [04-SwiftUI/01-observable-pattern.md](./04-SwiftUI/01-observable-pattern.md), [INTERVIEW-performance.md §4](./INTERVIEW-performance.md).

**Q4.2 — Property-wrapper map: `@State` / `@Bindable` / `@Environment` with `@Observable`.**
`@State var vm = VM()` owns an `@Observable` model. Pass it down plain (let child read it); use `@Bindable var vm` in the child when it needs `$vm.field` two-way bindings. `@Environment(VM.self)` for ambient dependencies injected via `.environment(vm)`. `@Published`/`@StateObject`/`@ObservedObject` are the old `ObservableObject` world.

**Q4.3 — `NavigationStack` with type-safe routing.**
`NavigationStack(path: $path)` where `path` is a `NavigationPath` or typed `[Route]`; `.navigationDestination(for: Route.self)` maps each route enum case to a view. Programmatic push/pop = mutate the array. FinVault pairs this with a Coordinator. **Deep dive:** [04-SwiftUI/02-navigation-stack.md](./04-SwiftUI/02-navigation-stack.md), [01-Architecture/04-navigation.md](./01-Architecture/04-navigation.md).

**Q4.4 — Why is my SwiftUI list janky and how do you fix it?**
Symptom→fix: unstable IDs → give `Identifiable` stable identity; heavy work in `body` → precompute in the model; full-image decode in cells → downsample to point×scale; wide invalidation → split into smaller views / narrower `@Observable` reads. **Deep dive:** [INTERVIEW-performance.md §4–6](./INTERVIEW-performance.md). Continues in [§7](#7-infinite-scroll-list-performance--background-fetch).

**Q4.5 — Bridge SwiftUI with existing UIKit/Combine.**
`UIViewRepresentable`/`UIViewControllerRepresentable` to host UIKit; `Coordinator` for delegates; bridge Combine→async via `.values` or wrap a publisher in `AsyncStream`. **Deep dive:** [INTERVIEW-combine-uikit-interop.md](./INTERVIEW-combine-uikit-interop.md).

---

## 5. Concurrency

**Q5.1 — Actor vs `@MainActor` vs `Task` — one line each.**
Actor = serial isolation domain protecting mutable state from data races. `@MainActor` = the actor that is the main thread (all UI). `Task` = a unit of async work; `Task {}` inherits actor context, `Task.detached {}` does not. **Deep dive:** [03-Concurrency/02-mainactor-actors.md](./03-Concurrency/02-mainactor-actors.md).

**Q5.2 — Where's the actor in FinVault and why?**
`SecureStoreActor` and `SwiftDataTransactionsStore` are actors guarding non-`Sendable` state (Keychain access pattern / `ModelContext`) so concurrent callers can't race. **Code:** [SecureStoreActor.swift](../FinVault/Data/Persistence/SecureStoreActor.swift).

**Q5.3 — Cancellation: cooperative, not preemptive — what's your duty?**
Swift won't kill a task; you must check `Task.isCancelled` / call `try Task.checkCancellation()` at boundaries and propagate `CancellationError`. Structured tasks (`async let`, `TaskGroup`) auto-cancel children when the parent is cancelled. **Deep dive:** [03-Concurrency/03-task-cancellation.md](./03-Concurrency/03-task-cancellation.md).

**Q5.4 — Run N independent fetches concurrently and combine.**
`async let a = …; async let b = …; let (x,y) = try await (a,b)` for a fixed set; `withThrowingTaskGroup` for a dynamic count. Both are structured → cancellation and errors propagate. **Deep dive:** [INTERVIEW-concurrency-deep.md](./INTERVIEW-concurrency-deep.md).

**Q5.5 — async/await vs Combine — when each?**
Default to async/await for new code (linear, cancellable, no retain-cycle traps). Reach for Combine when you need ongoing event streams / operators (debounce search, merge UI events) or you're in a Combine-heavy codebase. Per global rule: **prefer async/await for new Swift**.

---

## 6. Architecture & DI

**Q6.1 — Clean Architecture layers in FinVault and the dependency rule.**
Domain (entities, repository protocols, use cases) ← Data (repos, networking, persistence) and Presentation (Features/MVVM) depend inward; Domain depends on nothing. Dependencies point toward the stable core; outer layers are swappable. **Deep dive:** [01-Architecture/01-clean-architecture.md](./01-Architecture/01-clean-architecture.md).

**Q6.2 — MVVM + Coordinator — who owns navigation?**
ViewModel owns state + use-case calls (no navigation, no UIKit). Coordinator owns flow/navigation decisions. View is dumb and binds to the VM. Keeps VMs testable and reusable across flows. **Deep dive:** [01-Architecture/02-mvvm-coordinator.md](./01-Architecture/02-mvvm-coordinator.md).

**Q6.3 — DI without a framework — how and why?**
Manual composition root: one `AppContainer` builds and wires dependencies; constructor injection everywhere; protocols at boundaries so tests inject mocks. No 3rd-party DI (per project rule). **Decision:** [decisions/0001-manual-di-container.md](./decisions/0001-manual-di-container.md). **Code:** [DI/AppContainer.swift](../FinVault/DI/AppContainer.swift).

**Q6.4 — When and how do you modularize into SPM packages?**
Split when build times / ownership / reuse demand it: a `Core` (domain), `DesignSystem`, feature packages, each an SPM target with explicit public API. Enforces the dependency rule at compile time and parallelizes builds. **Deep dive:** [INTERVIEW-modularization.md](./INTERVIEW-modularization.md), **decision:** [decisions/0006-modularize-spm-packages.md](./decisions/0006-modularize-spm-packages.md).

**Q6.5 — Feature flags / staged rollout — why and how?**
Remote flags gate risky features and enable kill-switch + % rollout without a new build. **Code:** [Shared/FeatureFlags/](../FinVault/Shared/FeatureFlags/), **decision:** [decisions/0005-remote-feature-flags.md](./decisions/0005-remote-feature-flags.md), rollout playbook in [INTERVIEW-observability-rollout.md](./INTERVIEW-observability-rollout.md).

---

## 7. Infinite scroll, list performance & background fetch

> ✅ Reusable component built: [`PaginatedList.swift`](../FinVault/Features/Common/PaginatedList.swift) (`PaginationModel` + prefetch). Deep dive [11-Features/06-infinite-scroll.md](./11-Features/06-infinite-scroll.md). Data-side cursor pagination: [§2.5](#2-networking). Remaining: add a keyset method to the repo protocol + wire into TransactionsTab.

**Q7.1 — How does a SwiftUI `List`/`LazyVStack` give you "infinite" rows cheaply?**
Both are lazy: only on-screen (+ a small buffer) rows are realized; off-screen rows are released. That virtualization is what makes 50k rows feasible — memory stays bounded. The cost moves to *what each row does* (decode, layout), so keep rows cheap. **Deep dive:** [INTERVIEW-performance.md §6](./INTERVIEW-performance.md).

**Q7.2 — Trigger "load more" without a scroll-offset hack.**
Put an `.onAppear` on the **last** (or N-from-last) row; when it appears, ask the VM for the next page using the cursor. Guard with an `isLoadingPage` flag + a `hasMore` flag so you don't double-fire or loop at the end.

```swift
ForEach(vm.rows) { row in
    RowView(row)
        .onAppear { vm.rowAppeared(row) }   // VM: if row is near end & !isLoading & hasMore → loadNextPage()
}
if vm.isLoadingPage { ProgressView() }
```

**Q7.3 — Keep scrolling buttery while a page is fetched in the background.**
Fetch off the main actor (the repository/actor does the await), only hop to `@MainActor` to append results. Prefetch the *next* page when the user is ~one screen from the end so new rows are ready before they're seen. Never decode images or parse JSON on the main thread. **Deep dive:** [INTERVIEW-performance.md §7](./INTERVIEW-performance.md).

**Q7.4 — Background data refresh while the app is foregrounded vs backgrounded.**
Foreground: a `Task` on appear + pull-to-refresh + (optionally) a timer/stream. Backgrounded: `BGAppRefreshTask` (`BGTaskScheduler`) for short opportunistic refresh, `BGProcessingTask` for longer work — both are OS-budgeted, not guaranteed timing. **Deep dive:** [INTERVIEW-lifecycle-background.md](./INTERVIEW-lifecycle-background.md).

**Q7.5 — Image-heavy rows hitch on fast scroll. Fix sequence.**
Downsample with `CGImageSourceCreateThumbnailAtIndex` to `point × UIScreen.scale`; cache decoded thumbnails (`NSCache`) keyed by URL+size; cancel the decode when the row scrolls off; avoid plain `AsyncImage` in long lists (no downsample, no cross-scroll cache). **Deep dive:** [INTERVIEW-performance.md §5](./INTERVIEW-performance.md).

---

## 8. File downloads — multipart, resume, pause, background

> ✅ Now built — point to real code: [`BackgroundDownloadManager.swift`](../FinVault/Data/Networking/BackgroundDownloadManager.swift), deep dive [08-Networking/04-background-downloads.md](./08-Networking/04-background-downloads.md). Remaining: UI surface (a "Download statement" button).

**Q8.1 — Download a large file so it survives app suspension/termination.**
`URLSession(configuration: .background(withIdentifier:))` + `downloadTask`. The OS runs the transfer out-of-process and relaunches the app into the background to deliver completion via `URLSessionDownloadDelegate`. You must re-create the session with the **same identifier** on launch and implement `handleEventsForBackgroundURLSession` in the app delegate to call the stored completion handler.

**Q8.2 — Pause and resume a download without restarting from byte 0.**
`downloadTask.cancel(byProducingResumeData:)` gives you a `resumeData` blob; persist it. Resume with `session.downloadTask(withResumeData:)`. Under the hood it's an HTTP **Range** request (`Range: bytes=<offset>-`) validated against an `ETag`/`Last-Modified` so the server confirms the file didn't change. If the server ignores `Range` or the validator changed, you must restart.

**Q8.3 — Report progress correctly.**
Use `urlSession(_:downloadTask:didWriteData:totalBytesWritten:totalBytesExpectedToWrite:)` or observe `task.progress` (`Progress` object) — drive a SwiftUI `ProgressView(value:)`. Don't infer progress from chunk counts; trust the byte totals (and handle `NSURLSessionTransferSizeUnknown`).

**Q8.4 — "Multipart": clarify the two meanings.**
(a) **`multipart/form-data` upload** — many `Content-Disposition` parts in one body for file+fields uploads; build with boundary or `uploadTask(with:fromFile:)`. (b) **Multipart / chunked/parallel *download*** — split a large file into N `Range` requests fetched concurrently and stitched, for throughput on high-latency links. iOS doesn't give this for free; you implement range math + reassembly yourself (or rely on HTTP/2 multiplexing instead). Know which one the interviewer means.

**Q8.5 — Concurrency limits & fairness for many downloads.**
`HTTPMaximumConnectionsPerHost` + your own `OperationQueue`/`TaskGroup` cap; prioritize with `task.priority`; cancel off-screen/low-value transfers. Background sessions are throttled by the OS regardless — design for "eventually", not "now".

---

## 9. Cross-cutting quick Q&A

**Lifecycle/background — Q:** scene phases? `@Environment(\.scenePhase)` → `.active/.inactive/.background`; do save/secure-blur on `.inactive`, schedule `BGTask` on `.background`. [INTERVIEW-lifecycle-background.md](./INTERVIEW-lifecycle-background.md).

**Observability — Q:** how do you see prod health without 3rd-party SDKs? MetricKit (`MXMetricManager`) for crashes/hangs/launch/battery, `os.Logger` with privacy redaction + subsystems/categories, `os_signpost` for custom intervals. **Code:** [Shared/Observability/](../FinVault/Shared/Observability/), [Shared/Logging/](../FinVault/Shared/Logging/); **decision:** [decisions/0004-metrickit-first-observability.md](./decisions/0004-metrickit-first-observability.md).

**Logging privacy — Q:** how do you avoid leaking PII to logs? `Logger` interpolation is `.private` by default for dynamic values; mark only safe values `.public`. Never log tokens/amounts/account numbers. [10-Observability/01-oslog-subsystems.md](./10-Observability/01-oslog-subsystems.md).

**Testing — Q:** what's your pyramid here? Fast unit tests on use-cases/repos/mappers (Swift Testing), mock repositories at the protocol boundary, fewer integration/UI tests. [09-Testing/02-test-strategy.md](./09-Testing/02-test-strategy.md).

**Money correctness — Q:** how do you represent money? Minor units / `Decimal`, never `Double`; server-mediated to avoid client rounding drift. **Decision:** [decisions/0002-server-mediated-money.md](./decisions/0002-server-mediated-money.md), **code:** [Data/Networking/MoneyMinor.swift](../FinVault/Data/Networking/MoneyMinor.swift).

**Accessibility/l10n — Q:** baseline? Dynamic Type (no fixed font sizes), VoiceOver labels/traits, contrast, `LocalizedStringKey` + no string concatenation, RTL-safe layout. [INTERVIEW-accessibility-l10n.md](./INTERVIEW-accessibility-l10n.md) — *partial in code, see TODO*.

**CI/CD — Q:** pipeline? GitHub Actions builds/tests on PR, fastlane lanes for signing/TestFlight, version bump + changelog. [INTERVIEW-cicd-release.md](./INTERVIEW-cicd-release.md), [fastlane/](../../fastlane/), [.github/](../../.github/).

---

## 10. System design reps

Pre-built whiteboard answers (offline sync, money movement, feed at scale, etc.): [INTERVIEW-systemdesign-reps.md](./INTERVIEW-systemdesign-reps.md). Pair each rep with the matching deep-dive doc above.

---

## Feature TODO (gaps to build)

Building these turns "model answer" into "here's my code" — the difference between senior and architect signal. Priority order:

### 1. ✅ DONE — Resumable / background file download module  (closes [§8](#8-file-downloads--multipart-resume-pause-background))
- Built: [`BackgroundDownloadManager.swift`](../FinVault/Data/Networking/BackgroundDownloadManager.swift) — background `URLSession`, pause/resume via persisted `resumeData`, progress `AsyncStream<DownloadEvent>`, app-relaunch re-association via `taskDescription`.
- Doc: [08-Networking/04-background-downloads.md](./08-Networking/04-background-downloads.md).
- Remaining: UI "Download statement" button + app-delegate `handleEventsForBackgroundURLSession` hook + tests (stubbed `URLProtocol`).

### 2. ✅ DONE — Infinite-scroll component + prefetch  (closes UI half of [§7](#7-infinite-scroll-list-performance--background-fetch))
- Built: [`PaginatedList.swift`](../FinVault/Features/Common/PaginatedList.swift) — generic `PaginationModel` (`@MainActor @Observable`, prefetch-distance trigger, `phase`/`hasMore` guards) + `PaginatedList` view with load/retry/end footer.
- Doc: [11-Features/06-infinite-scroll.md](./11-Features/06-infinite-scroll.md).
- Remaining: add a keyset method (`transactions(after:limit:)`) to `PaymentsRepositorying`/`TransactionsRepositorying` + conformers, then wire `PaginatedList` into TransactionsTab "See all history"; pull-to-refresh + `BGAppRefreshTask`.

### 3. ✅ DONE — Persistence-comparison doc  (deepens [§3](#3-databases--persistence))
- Built: [06-Data-Layer/06-persistence-options.md](./06-Data-Layer/06-persistence-options.md) — full options table, SwiftData-vs-Core-Data, migration notes, FinVault rationale.
- Remaining (optional): a tiny Core Data store alongside SwiftData to demo migration + `NSFetchedResultsController` for the "used both?" question.

### 4. ✅ DONE (baseline) — Accessibility hardening  (deepens [§9](#9-cross-cutting-quick-qa))
- Built: VoiceOver labels on [`FinAmountText`/`FinDeltaPill`](../FinVault/DesignSystem/FinComponents.swift) — amounts/deltas now announce as words, not raw glyphs/arrows.
- Remaining: Dynamic Type audit across screens, VoiceOver labels on remaining custom components, contrast check, RTL pass.

---

## Change log
- 2026-06-22 — Created. First Q&A-format doc; coverage matrix over all 15 INTERVIEW docs + NN-sections; new content for persistence comparison (§3), infinite scroll (§7), file downloads (§8); Feature TODO for the 3 code gaps.
- 2026-06-22 — Built Feature TODO #1: `BackgroundDownloadManager` + doc; §8 flipped to ✅.
- 2026-06-22 — Built Feature TODO #2 (`PaginatedList`), #3 (persistence-options doc), #4 baseline (VoiceOver labels on amount/delta components). All matrix rows now ✅ (with noted wiring/audit remainders).
