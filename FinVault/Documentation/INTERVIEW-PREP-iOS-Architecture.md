---
title: iOS Architecture Interview Prep — Grounded in FinVault
audience: Senior / Lead / Architect iOS (10–15+ yrs)
status: living document
last-updated: 2026-06-08
---

# iOS Architecture Interview Prep — The FinVault Playbook

> **What this is.** A single, self-contained study resource for a senior/lead/architect iOS interview, every concept anchored to **real code in this repo** (FinVault — a regulated fintech app on SwiftUI + Clean Architecture + Supabase). Read a concept, then see exactly how a production app implements it.
>
> **How to read it.** Sections are collapsible (`▸` triangles). Skim the headers, expand what you need. Each part ends with **"What the interviewer is really testing"** and **rapid-fire Q&A**. The last two parts are a full **Q&A bank** and a **gap-checklist TODO** of topics to master.

---

## Table of contents

| # | Part | Covers your ask |
|---|------|-----------------|
| 0 | [How to use + the senior bar](#part-0) | (1) Senior/architect mindset |
| 1 | [Architecture: Clean + MVVM + Coordinator + DI](#part-1) | (1)(2) |
| 2 | [Core iOS concepts a modern app must have](#part-2) | (2) |
| 3 | [System design for iPhone — the Transfer case study](#part-3) | (3) |
| 4 | [Safety & Security in iOS](#part-4) | (4) |
| 5 | [Networking & API management](#part-5) | (5) |
| 6 | [Database & Supabase](#part-6) | (6) |
| 7 | [Claude / AI in modern app development](#part-7) | (9) |
| 8 | [Interview Q&A bank (rapid fire)](#part-8) | (7) |
| 9 | [TODO — topic mastery checklist](#part-9) | (8) |

---

<a name="part-0"></a>
## Part 0 — How to use this + the senior/architect bar

At 15+ years the interview is **not** "do you know `weak self`". It tests whether you can:

1. **Own a system boundary** — draw the layers, justify each, defend trade-offs.
2. **Reason about failure** — what breaks, blast radius, how you contain it.
3. **Make security & money correctness non-negotiable** — at-rest, in-transit, in-use.
4. **Lead** — testability, team velocity, migration strategy, "why not the simpler thing".

The cheat code: **have one real system in your pocket and narrate it.** This doc makes FinVault that system. When asked "how do you structure an app", you don't recite theory — you describe the container, the use case, the repository swap, the audited transfer.

<details>
<summary><b>▸ FinVault in one paragraph (your opening line)</b></summary>

> "FinVault is a regulated-fintech iOS app: SwiftUI presentation, an `@Observable` MVVM + Coordinator layer, a pure Swift **Domain** layer (entities, repository *protocols*, use cases, a typed `VaultError`), and a **Data** layer with interchangeable Live (Supabase PostgREST) / Mock / Cached repository implementations selected at runtime by a single `AppContainer`. Money-moving operations are **server-mediated** through Supabase Edge Functions backed by atomic Postgres RPCs, gated by biometric re-auth + App Attest, and every sensitive action is written to an append-only audit log. Security is layered: Keychain + CryptoKit at rest, certificate pinning + JWT in transit, Row-Level Security on every table server-side."

That single paragraph hits architecture, concurrency, security, networking, and backend. Everything below expands one clause of it.
</details>

---

<a name="part-1"></a>
## Part 1 — Architecture: Clean + MVVM + Coordinator + DI

### 1.1 The layer map

```mermaid
flowchart TD
    subgraph P[Presentation - SwiftUI]
        V[Views] --> VM["@Observable ViewModels"]
        C[AppCoordinator / NavigationStack]
    end
    subgraph D[Domain - pure Swift, no UIKit/Foundation-net]
        UC[Use Cases] --> RP[Repository PROTOCOLS]
        E[Entities: Account, Money, Transaction]
        ER[VaultError - typed]
    end
    subgraph DA[Data]
        LIVE[Live repos -> SupabaseREST] --> NET[(Supabase PostgREST / Edge Fns)]
        MOCK[Mock repos -> fixtures]
        CACHE[Cached repos - decorator]
        SEC[Security: Keychain, Crypto, Biometric, Attest]
    end
    VM --> UC
    CACHE -.wraps.-> LIVE
    RP -. implemented by .- LIVE
    RP -. implemented by .- MOCK
    RP -. implemented by .- CACHE
    AC[AppContainer - DI] --> VM
    AC --> UC
    AC --> CACHE
    AC --> SEC
```

**The dependency rule** (the thing they want you to say): arrows point *inward*. Domain knows nothing about SwiftUI, URLSession, or Supabase. Data and Presentation depend on Domain's **protocols**, never the reverse. That's what makes the whole app testable and the backend swappable.

<details>
<summary><b>▸ Why each layer exists (defend it in 1 line each)</b></summary>

| Layer | Exists so that… | FinVault proof |
|-------|-----------------|----------------|
| **Domain** | Business rules survive any UI/backend rewrite; unit-testable with zero mocks of UIKit | `SubmitTransferUseCase.validate(...)` is pure, sync, throws typed errors |
| **Data** | The *source* of data is an implementation detail you can swap | `accountsRepository` is Live, Mock, **or** Cached — chosen at launch |
| **Presentation** | UI state is derived, not owned; views are dumb | `@Observable` VMs hold state, views just render |
| **DI (AppContainer)** | One place wires the graph; no singletons leaking everywhere | [`AppContainer.swift`](../FinVault/DI/AppContainer.swift) |
</details>

### 1.2 Dependency Injection — the `AppContainer`

FinVault uses **manual constructor injection** through one `@MainActor` container. No third-party DI framework (a deliberate senior call — fewer deps, full compile-time safety, zero magic).

```swift
@MainActor
final class AppContainer {
    // Lazy graph nodes — built once, on first use, in dependency order.
    lazy var keychainService: any KeychainServicing = KeychainService(service: "…keychain")
    lazy var cryptoService: any CryptoServicing = CryptoService(keychain: keychainService)

    // Runtime swap: Live (Supabase) when keys exist, else Mock — same protocol type.
    lazy var accountsRepository: any AccountsRepositorying = {
        if let rest = supabaseREST {
            return CachedAccountsRepository(live: LiveAccountsRepository(rest: rest), cache: cacheStore)
        }
        return MockAccountsRepository(store: secureStore)
    }()

    // Use cases are made via factory methods so each gets a fresh, fully-wired instance.
    func makeSubmitTransferUseCase() -> any SubmitTransferUseCasing {
        SubmitTransferUseCase(
            accountsRepository: accountsRepository,
            transactionsRepository: transactionsRepository,
            auditLog: auditLogRepository,
            biometricAuthenticator: biometricAuthenticator,
            appAttestService: appAttestService
        )
    }
}
```
> Real source: [`AppContainer.swift:101-106`](../FinVault/DI/AppContainer.swift#L101-L106), [`:240-248`](../FinVault/DI/AppContainer.swift#L240-L248)

<details>
<summary><b>▸ DI design decisions an interviewer will probe</b></summary>

- **`lazy var` vs `func make…`** — Stateful, shared singletons (Keychain, repositories, cache) are `lazy var`: built once. Use cases are `func make…`: stateless, cheap, made fresh so they never accumulate state.
- **`any Protocol` everywhere** — existential boxes. The cost is a small dynamic-dispatch hit; the gain is the runtime Live/Mock/Cached swap. For a money app, swappability + testability >> micro-perf. (Mention you'd reach for generics/`some` if a hot path showed up in Instruments.)
- **Why not Resolver/Swinject/Factory?** — runtime registration trades compile-time safety for convenience. With ~20 repos the manual container is still readable and the compiler catches a missing dependency. No magic, no reflection.
- **`@MainActor` on the container** — it's touched from view construction (main thread) and hands out `@MainActor` view models; annotating the whole thing removes hop noise. Repositories it builds are `actor`s, so heavy work still leaves the main thread.
- **Testability** — inject a container with Mock repos and `StubVaultBiometricAuthenticator(mode: .alwaysSucceed)` (driven by launch args `-fakeBiometricSuccess`) → deterministic UI tests with no backend.
</details>

### 1.3 MVVM + Coordinator

- **View** — declarative, stateless, binds to a VM. No business logic.
- **ViewModel** — `@Observable` (Observation framework, iOS 17+), `@MainActor`, owns view state, calls **use cases**, maps results/errors to display state. Never imports `URLSession` or `Supabase`.
- **Coordinator** — owns navigation. `AppCoordinator` decides splash → unlock → root tabs, drives a `NavigationStack` path, and handles deep-link / auth-callback URLs. Views push *intents*, not destinations.

```mermaid
sequenceDiagram
    participant View
    participant VM as "@Observable VM"
    participant UC as Use Case
    participant Repo as Repository (protocol)
    View->>VM: .task { await load() }
    VM->>UC: execute()
    UC->>Repo: fetchAccounts()
    Repo-->>UC: [Account] (or throws VaultError)
    UC-->>VM: domain result
    VM-->>View: state = .loaded / .error(msg)
```

<details>
<summary><b>▸ "Why MVVM over VIPER/TCA/MVC?" (have the answer ready)</b></summary>

- **vs MVC** — UIKit MVC pushed everything into view controllers ("Massive VC"). SwiftUI + `@Observable` makes MVVM the natural, low-ceremony fit.
- **vs VIPER** — VIPER's Presenter/Interactor/Router split is heavy; FinVault gets the same separation cheaper: Interactor≈UseCase, Router≈Coordinator, Presenter≈ViewModel, but without the protocol explosion per screen.
- **vs TCA (The Composable Architecture)** — TCA gives great testability + unidirectional flow but adds a big dependency, a learning curve, and reducer boilerplate. FinVault's rule (no 3rd-party deps unless needed) plus `@Observable` already yields testable, predictable state. You'd argue *for* TCA on a very large team needing enforced uniformity; *against* it for a lean, security-focused app where you want to read every line.
- **The honest senior answer:** "Architecture is a team decision optimizing for testability, onboarding speed, and blast-radius. I picked MVVM+Coordinator+Clean because it keeps Domain pure and lets me swap the entire backend without touching a view — which I prove with the Live/Mock repo split."
</details>

**What the interviewer is really testing in Part 1:** can you *justify* structure with trade-offs, not just name patterns. Always answer "why" and "what's the cost".

---

<a name="part-2"></a>
## Part 2 — Core iOS concepts a modern app must have

Each concept below: **what it is → why it matters → FinVault example**. These are the must-knows for any 2026 app.

### 2.1 Structured Concurrency (async/await, actors, Sendable, @MainActor)

<details open>
<summary><b>▸ The model</b></summary>

- **async/await** replaces completion handlers — linear, throwing, cancellable code.
- **`actor`** — a reference type that serializes access to its mutable state, killing data races by construction. FinVault's `SupabaseREST` is an `actor`: one network client, all access auto-synchronized.
- **`@MainActor`** — pins code to the main thread. View models and the container are `@MainActor`; UI state mutations are always main-thread safe.
- **`Sendable`** — a type the compiler proves is safe to cross concurrency boundaries. Domain entities are `struct … : Sendable`.
- **`@Sendable` closures** — the JWT token provider is `(@Sendable () async throws -> String?)?` so it can be called from inside the `SupabaseREST` actor safely.
</details>

```swift
actor SupabaseREST {                                  // serialized state, no locks
    private let accessTokenProvider: (@Sendable () async throws -> String?)?

    func select<T: Decodable & Sendable>(from table: String, query: …) async throws -> [T] {
        var req = URLRequest(url: url)
        await applyAuthHeaders(to: &req)              // await another actor-isolated step
        let (data, response) = try await session.data(for: req)
        guard (200..<300).contains(http.statusCode) else {
            throw NetworkError.httpError(statusCode: http.statusCode, data: data)
        }
        return try decoder.decode([T].self, from: data)
    }
}
```
> [`SupabaseREST.swift:12-106`](../FinVault/Data/Networking/SupabaseREST.swift#L12-L106)

**Interview traps to pre-empt:**
- *"async/await vs Combine?"* — async/await for one-shot/request-response (FinVault default per house rule); Combine/`AsyncSequence` for streams. Don't mix without reason.
- *"How do you avoid data races?"* — actors for shared mutable state, `Sendable` to let the compiler enforce it, `@MainActor` for UI. "I let the type system prove safety instead of code review catching locks."
- *"Cancellation?"* — `Task` cancels cooperatively; SwiftUI `.task {}` cancels on view disappearance automatically. Check `Task.isCancelled` / let `try await` propagate `CancellationError` in long loops.

### 2.2 The Observation framework (`@Observable`, iOS 17+)

`@Observable` replaced `ObservableObject` + `@Published`. Views auto-track *only the properties they actually read*, so re-renders are surgical instead of "any published change redraws everything."

```swift
@MainActor @Observable
final class TransferViewModel {
    var state: ViewState = .idle      // reading `state` in the view subscribes the view to it
    private let submit: any SubmitTransferUseCasing
    func send() async { /* call use case, set state */ }
}
```
> **Why it matters in an interview:** know the migration story (`ObservableObject`→`@Observable`, `@StateObject`→`@State`, `@EnvironmentObject`→`@Environment`) and the perf win (fine-grained dependency tracking).

### 2.3 Typed, layered error model

A money app cannot throw stringly-typed errors. FinVault has **one** root error with per-domain cases, each carrying both a **user message** and a **technical reason**.

```swift
enum VaultError: LocalizedError, Equatable {
    case biometric(BiometricFailure)
    case validation(ValidationFailure)
    case transfer(TransferFailure)
    case network(NetworkFailure)
    // …14 domains
    var errorDescription: String? { /* user-facing */ }
    var failureReason: String?   { /* technical, for logs */ }
}

enum BiometricFailure: Equatable {
    case lockedOut, notEnrolled, userCancelled, authenticationFailed /* … */
    var userMessage: String { /* "Biometrics locked. Use your passcode." */ }
    var technicalReason: String { /* "LAError.biometryLockout" */ }
}
```
> [`VaultError.swift:3-90`](../FinVault/Domain/Errors/VaultError.swift#L3-L90)

**Why senior-grade:** exhaustive `switch` (compiler forces you to handle new cases), `Equatable` (assert exact errors in tests), and a clean split between *what the user sees* and *what the log records* — you never leak `LAError.biometryLockout` to a user or a friendly string to your telemetry.

### 2.4 Caching via the Decorator pattern

Every repo can be wrapped by a `Cached…` decorator that adds an in-memory cache **without the live repo or the use case knowing**.

```mermaid
flowchart LR
    UC[Use Case] --> CR["CachedAccountsRepository (decorator)"]
    CR -->|cache hit| MEM[(CacheStore)]
    CR -->|miss| LIVE[LiveAccountsRepository] --> REST[(SupabaseREST)]
```

```swift
// AppContainer wires the decorator transparently — same protocol type out.
return CachedAccountsRepository(live: LiveAccountsRepository(rest: rest), cache: cacheStore)
```
> [`AppContainer.swift:101-106`](../FinVault/DI/AppContainer.swift#L101-L106). Decorator = open/closed principle: add caching by composition, not by editing the live repo.

### 2.5 Testing strategy

- **Domain unit tests** — use cases tested in isolation with Mock repos + stub authenticators. Pure logic, no async flakiness. (`SubmitTransferUseCase.validate` is sync & exhaustively testable.)
- **ViewModel tests** — recent commits added VM unit tests for Home/Wealth/Transfer.
- **UI tests** — launch args (`-uiTest`, `-fakeBiometricSuccess`, `-fakeBiometricFailure`) flip the container into a deterministic mock world.

```swift
// Determinism injected at the boundary, not mocked mid-flow:
if fakeBiometricSuccess { return StubVaultBiometricAuthenticator(mode: .alwaysSucceed) }
```
> [`AppContainer.swift:84-88`](../FinVault/DI/AppContainer.swift#L84-L88)

<details>
<summary><b>▸ Other must-have concepts (checklist with one-liners)</b></summary>

| Concept | FinVault stance |
|---------|-----------------|
| **Navigation** | `NavigationStack` + value-typed path owned by `AppCoordinator`; type-safe deep links |
| **Dependency rule / SOLID** | enforced by protocol-only Domain; D in SOLID = the repo protocols |
| **Money correctness** | `Money` value type + minor-units (`MoneyMinor`) — never `Double` for currency |
| **Value vs reference** | entities are `struct`s (value, `Sendable`, `Equatable`); services are `actor`/`class` |
| **Feature flags / env** | `ProcessInfo` env + launch args drive Live-API and biometric stubs |
| **Localization-ready errors** | `LocalizedError` conformance on `VaultError` |
| **Design system** | `FinColors`/`FinTypography`/`FinSpacing` tokens; no raw colors in features |
| **Accessibility** | Dynamic Type via typography tokens; semantic labels (call this out — interviewers love it) |
</details>

**What the interviewer is really testing in Part 2:** breadth + the ability to say *why* a modern app needs each, not just that iOS offers it.

---

<a name="part-3"></a>
## Part 3 — System design for iPhone: the **Transfer** case study

iOS system-design rounds ask you to design a feature end-to-end: client layers, network, backend, failure, security, scale. FinVault's money transfer is the perfect worked example — **memorize this flow and you can answer most fintech system-design prompts.**

### 3.1 The full request lifecycle

```mermaid
sequenceDiagram
    autonumber
    participant U as User
    participant V as TransferView
    participant VM as TransferViewModel
    participant UC as SubmitTransferUseCase
    participant BIO as BiometricAuthenticator
    participant ATT as AppAttestService
    participant EF as Edge Function /transfer
    participant RPC as execute_transfer (Postgres RPC)
    participant DB as Postgres + RLS

    U->>V: tap "Send ₹X"
    V->>VM: confirm()
    VM->>UC: execute(request)
    UC->>BIO: authenticate("Authorize this transfer")
    BIO-->>UC: ok (or -> audit + throw reauthRequired)
    UC->>ATT: assertion(for: payload)   %% device integrity
    UC->>EF: POST /transfer + JWT + Idempotency-Key
    EF->>ATT: verifyAppAttest(req)       %% server re-checks
    EF->>EF: authenticate(JWT) + validate shape
    EF->>RPC: rpc execute_transfer(...)
    RPC->>DB: BEGIN; balance check; debit; credit; ledger x2; audit; idempotency; COMMIT
    DB-->>RPC: ok / pg error
    RPC-->>EF: receipt / error code
    EF-->>UC: 200 receipt / 4xx
    UC-->>VM: TransferReceipt (or VaultError)
    VM-->>V: success screen / error
```

### 3.2 The client-side use case (real code)

```swift
func execute(_ request: TransferRequest) async throws -> TransferReceipt {
    // 1. Re-authenticate with biometrics for THIS action
    do { try await biometricAuthenticator.authenticate(reason: "Authorize this transfer") }
    catch {
        try? await auditLog.append(.init(…, kind: .transferFailed, outcome: .failure, detail: "Re-auth denied"))
        throw VaultError.transfer(.reauthRequired)
    }
    // 2. Device-integrity assertion over the signed payload
    let payload = try JSONEncoder().encode(TransferAssertionPayload(request: request))
    _ = try? await appAttestService.assertion(for: payload)
    // 3. Validate against fresh balances (defense in depth — server validates too)
    let accounts = try await accountsRepository.fetchAccounts()
    try validate(request, accounts: accounts)
    // 4. Apply (in production: the server RPC owns atomicity)
    try await accountsRepository.applyTransfer(from: …, to: …, amount: …)
    // 5. Ledger + audit
    try await transactionsRepository.append(txn)
    try await auditLog.append(.init(…, kind: .transferSucceeded, outcome: .success, …))
    return receipt
}
```
> [`SubmitTransferUseCase.swift:49-105`](../FinVault/Domain/UseCases/SubmitTransferUseCase.swift#L49-L105)

### 3.3 Why the money move is **server-mediated** (the key senior insight)

The client never does debit-then-credit as two writes. Both legs + the balance check + the two ledger rows + the audit event + idempotency all commit in **one Postgres transaction** inside the `execute_transfer` RPC. The Edge Function is only a gateway: authenticate, verify App Attest, validate shape, map errors.

```ts
// supabase/functions/transfer/index.ts — the gateway, NOT the logic
const attest = verifyAppAttest(req);            // 1. device integrity
if (!attest.ok) return error("attestation_required", 401);
const ctx = await authenticate(req);            // 2. valid JWT
if (!ctx) return error("unauthorized", 401);
// 3. shape validation … then 4. hand the whole thing to one atomic RPC:
const { data, error: rpcError } = await ctx.client.rpc("execute_transfer", {
    p_source_id, p_destination_id, p_amount_minor, p_currency, p_memo, p_idempotency_key,
});
```
> [`supabase/functions/transfer/index.ts`](../../supabase/functions/transfer/index.ts)

<details>
<summary><b>▸ The five things this design buys you (say these out loud in the interview)</b></summary>

1. **Atomicity / no half-transfers** — debit and credit can't partially apply; a crash rolls back the whole transaction. *Never two client writes.*
2. **Idempotency** — the client sends an `Idempotency-Key`; a retried request (flaky network, user double-tap) replays the same result instead of double-charging. Stored in an `idempotency_keys` table that only `service_role` can touch.
3. **Server is the source of truth** — client validation is UX (fast feedback); the RPC re-checks balance under RLS so a tampered client can't overspend.
4. **Defense in depth** — App Attest is verified on device *and* re-verified server-side; JWT gates the function; RLS gates the rows.
5. **Auditability** — the audit row is written *inside the same transaction*, so you can never have a successful transfer with no audit trail (a compliance requirement).
</details>

### 3.4 A reusable framework for ANY iOS system-design question

```mermaid
flowchart TD
    A[1. Clarify scope + scale<br/>users, RPS, offline?] --> B[2. Draw client layers<br/>View / VM / UseCase / Repo]
    B --> C[3. Data flow<br/>fetch, cache, pagination, sync]
    C --> D[4. Network contract<br/>endpoints, auth, retry, idempotency]
    D --> E[5. Persistence<br/>at-rest store, cache invalidation]
    E --> F[6. Security<br/>authn/z, transport, device integrity]
    F --> G[7. Failure + edge cases<br/>offline, conflicts, partial writes]
    G --> H[8. Trade-offs + what you'd cut for v1]
```

<details>
<summary><b>▸ Apply the framework to a classic prompt: "Design an offline-capable transactions feed"</b></summary>

1. **Scope** — read-heavy, paginated, must show last-known data offline, eventual consistency OK.
2. **Layers** — `TransactionsView` → `VM` → `LoadTransactionHistoryUseCase` → `TransactionsRepositorying`.
3. **Data flow** — Cached decorator returns memory cache instantly, fires a background refresh; cursor/keyset pagination on `(date, id)`.
4. **Network** — PostgREST `GET /transactions?order=date.desc&limit=50` with `Range` headers; JWT bearer; retry idempotent GETs with backoff.
5. **Persistence** — SwiftData/SQLite mirror for true offline; cache invalidation by TTL + on write-through.
6. **Security** — RLS scopes rows to `auth.uid()`; balances/PAN never cached in plaintext.
7. **Failure** — show stale + a "last updated" stamp; reconcile on reconnect; conflicts resolved server-authoritative.
8. **Trade-offs** — v1 = memory cache + refresh (already in repo); v2 = durable offline store. *Name what you defer and why.*
</details>

**What the interviewer is really testing in Part 3:** can you move fluidly between client architecture and backend correctness, and do you reach for atomicity + idempotency the moment money is involved.

---

<a name="part-4"></a>
## Part 4 — Safety & Security in iOS

Security questions separate seniors from architects. Frame everything as the three states of data: **at rest, in transit, in use.** FinVault has a layer for each.

```mermaid
flowchart LR
    subgraph AtRest[At rest]
        KC[Keychain - keys/tokens]
        CK[CryptoKit - field encryption]
        SS[SecureStoreActor - encrypted blobs]
    end
    subgraph InTransit[In transit]
        PIN[Certificate / SPKI pinning]
        JWT[JWT bearer + anon apikey]
        TLS[ATS / TLS 1.2+]
    end
    subgraph InUse[In use]
        BIO[Biometric re-auth per action]
        ATT[App Attest device integrity]
        AUD[Append-only audit log]
    end
    subgraph Server[Server side]
        RLS[Row-Level Security]
        EF[Edge Function gateways]
    end
```

### 4.1 At rest — Keychain, CryptoKit, SecureStore

```swift
lazy var keychainService: any KeychainServicing = KeychainService(service: "com.…keychain")
lazy var cryptoService:   any CryptoServicing   = CryptoService(keychain: keychainService)
lazy var secureStore:     SecureStoreActor      = SecureStoreActor(crypto: cryptoService)
```
> [`AppContainer.swift:81-99`](../FinVault/DI/AppContainer.swift#L81-L99)

<details>
<summary><b>▸ What each does + the talking points</b></summary>

- **Keychain** — the OS-backed secure store for small secrets (JWT, symmetric keys). Talk about **access control flags**: `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` (not synced to iCloud, only when device unlocked) and `SecAccessControl` with `.biometryCurrentSet` so a key is gated by the *current* enrolled biometrics — re-enrolling a face invalidates it.
- **CryptoKit** — modern, misuse-resistant crypto. `AES.GCM` for authenticated encryption (confidentiality + tamper detection), `SymmetricKey` stored in Keychain, key rotation via `RotateKeyUseCase`. Never roll your own crypto; never use ECB.
- **SecureStoreActor** — an `actor` wrapping `cryptoService`: encrypts domain blobs before they touch disk, serializes access. Mock repos persist through it so even local fixtures are encrypted at rest.
- **Key rotation** — `makeRotateKeyUseCase()` exists and writes an audit event. Architects mention key lifecycle, not just "I use Keychain".
</details>

### 4.2 In use — Biometrics, App Attest, Audit log

- **Biometric re-auth per sensitive action** (not just at login). Every money/PII operation calls `biometricAuthenticator.authenticate(reason:)`. Failure is audited and converted to `VaultError.transfer(.reauthRequired)`.
- **App Attest** — Apple's DeviceCheck attestation proves the request comes from a genuine, unmodified build of your app on real hardware (anti-tamper, anti-bot). FinVault asserts over the *signed transfer payload* on device and **re-verifies server-side** in the Edge Function.
- **Audit log** — append-only, written inside the same flow as the action. Compliance needs an immutable trail: who did what, when, success/failure.

```swift
// Biometric stubs are injected for tests — the prod path uses LAContext under the hood.
lazy var biometricAuthenticator: any BiometricAuthenticating = {
    if fakeBiometricSuccess { return StubVaultBiometricAuthenticator(mode: .alwaysSucceed) }
    if fakeBiometricFailure { return StubVaultBiometricAuthenticator(mode: .alwaysFail(.biometric(.authenticationFailed))) }
    return VaultBiometricAuthenticator(keychain: keychainService)
}()
```
> [`AppContainer.swift:84-95`](../FinVault/DI/AppContainer.swift#L84-L95)

### 4.3 In transit — Pinning, JWT, ATS

- **Certificate / SPKI pinning** — `CertificatePinningValidator(pinnedSPKIHashes:)` validates the server's public-key hash in the `URLSession` delegate, defeating a rogue CA / corporate MITM proxy. Pin the **SPKI (public key)**, not the leaf cert, so cert renewal doesn't brick the app; keep a backup pin.
- **JWT bearer + anon key** — every PostgREST/Edge call carries `apikey: <anon>` and `Authorization: Bearer <user-jwt>`. The user JWT is the identity RLS keys off of.
- **ATS** — App Transport Security forces TLS 1.2+; no arbitrary HTTP exceptions in a fintech build.

```swift
private func applyAuthHeaders(to req: inout URLRequest) async {
    req.setValue(anonKey, forHTTPHeaderField: "apikey")
    if let token = try? await accessTokenProvider?(), let token, !token.isEmpty {
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    } else {
        req.setValue("Bearer \(anonKey)", forHTTPHeaderField: "Authorization")  // pre-auth fallback
    }
}
```
> [`SupabaseREST.swift:222-231`](../FinVault/Data/Networking/SupabaseREST.swift#L222-L231)

### 4.4 Server side — RLS (covered fully in Part 6)

Even a perfectly compromised client can only ever see its own rows: Postgres **Row-Level Security** filters every query by `auth.uid()`. Client security is layer 1; RLS is the backstop.

<details>
<summary><b>▸ Security questions you must be able to answer cold</b></summary>

| Question | Crisp answer |
|----------|--------------|
| Where do you store a JWT? | Keychain, `…ThisDeviceOnly`, never `UserDefaults`/plist. |
| How do you protect a PAN/CVV on screen? | Reveal behind biometric (`RevealCardPANUseCase` + audit), never log it, mask by default, exclude from screenshots/`isSecureTextEntry`. |
| Jailbreak / tamper detection? | App Attest is the Apple-blessed signal; pair with server verification. Heuristic JB checks are bypassable — treat as telemetry, not a gate. |
| Prevent replay of a transfer? | Idempotency key + server-side nonce in the attested payload. |
| Secrets in the app binary? | Anon/public keys only (safe by design). Real secrets (service_role, AI keys) live **server-side** in Edge Functions — that's why AI is server-mediated. |
| Pinning maintenance risk? | Pin SPKI + keep a backup pin + remote-config the pin set so a cert change isn't an app-store emergency. |
| OWASP MASVS? | Name-drop it: insecure storage, weak crypto, insecure comms, code tampering — FinVault addresses each. |
</details>

**What the interviewer is really testing in Part 4:** do you think in *layers and threat models* (defense in depth), and do you know that the client is never trusted — the server enforces.

---

<a name="part-5"></a>
## Part 5 — Networking & API management

### 5.1 The networking stack

```mermaid
flowchart TD
    REPO[Live Repository] --> REST[actor SupabaseREST]
    REST -->|GET/POST/PATCH/DELETE| PG[(PostgREST /rest/v1)]
    REST -->|POST| FN[(Edge Functions /functions/v1)]
    REST --> AUTH[applyAuthHeaders: apikey + Bearer JWT]
    REST --> DEC[JSONDecoder convertFromSnakeCase + ISO8601]
    AC[AppContainer] -->|mock vs live by env| REPO
```

FinVault talks to Supabase two ways, both through one `actor SupabaseREST`:
- **PostgREST** for plain table CRUD (`select/insert/update/delete`).
- **Edge Functions** (`invokeFunction`) for server-mediated logic (transfers, pay-bill, AI, delete-account, attest).

### 5.2 Senior-grade details an interviewer will reward

<details open>
<summary><b>▸ The decisions baked into SupabaseREST</b></summary>

- **One `actor`, one `URLSession`** — connection reuse, race-free, injectable session (`session: URLSession = .shared`) for tests.
- **snake_case ↔ camelCase** — `keyDecodingStrategy = .convertFromSnakeCase` / `.convertToSnakeCase`, so DB `requires_consumer_number` maps to Swift `requiresConsumerNumber` for free. Enum mismatches (`credit_card` ↔ `creditCard`) get a dedicated `*DTO`, **never** leak into Domain.
- **Robust date parsing** — PostgREST emits `timestamptz` with microseconds; stock `.iso8601` rejects it. FinVault tries fractional-seconds first, then plain. *This is the kind of real-world gotcha that signals experience.*
- **Typed `NetworkError`** — `invalidURL`, `httpError(statusCode:data:)`, `decodingError`, `networkError`. Non-2xx carries the raw body so the caller can log the server's error JSON.
- **DTO boundary** — writes encode small per-call `Encodable` structs (control over columns/money/dates), never domain entities. Keeps Domain pure and the wire format explicit.
- **Auth abstraction** — `accessTokenProvider: (@Sendable () async throws -> String?)?` is injected, so the REST client doesn't know *how* tokens are obtained (Supabase session, mock, refreshed).
- **`currentUserID()`** — decodes the JWT `sub` claim locally (base64url) to set `user_id` on inserts that RLS's `WITH CHECK` requires. Knowing why the column has no `auth.uid()` default = backend fluency.
</details>

### 5.3 Idempotency, retries, and mode-switching

```swift
func invokeFunction<Body: Encodable & Sendable>(_ name: String, body: Body, idempotencyKey: String? = nil) async throws {
    if let idempotencyKey { req.setValue(idempotencyKey, forHTTPHeaderField: "Idempotency-Key") }
    // … POST, map non-2xx -> NetworkError.httpError
}
```
> [`SupabaseREST.swift:142-162`](../FinVault/Data/Networking/SupabaseREST.swift#L142-L162)

- **Idempotency-Key** on every mutating function call → safe retries (covered in Part 3).
- **Mock vs Live at the boundary** — `NetworkClient(mode: .mock(bundle:))` vs `.live(baseURL:)`, chosen by `useLiveAPI` (launch arg or env). Demos, UI tests, and offline dev all run against bundled JSON; nothing else in the app changes.

```swift
lazy var apiClient: NetworkClient = {
    guard useLiveAPI else { return NetworkClient(mode: .mock(bundle: .main)) }
    return NetworkClient(mode: .live(baseURL: liveAPIBaseURL), accessTokenProvider: …)
}()
```
> [`AppContainer.swift:70-79`](../FinVault/DI/AppContainer.swift#L70-L79)

<details>
<summary><b>▸ API-management talking points (retry, pagination, versioning, observability)</b></summary>

- **Retry policy** — exponential backoff + jitter on **idempotent** verbs (GET, or POST with idempotency key) only; never blind-retry a non-idempotent write. Bounded attempts, respect `Retry-After`.
- **Pagination** — keyset/cursor over offset for stable feeds (`order=date.desc&limit=N` + range).
- **Token refresh** — single-flight refresh (one refresh, queued callers) to avoid stampedes; the injected `accessTokenProvider` is the seam for it.
- **Versioning** — additive DTOs + tolerant decoding (optional new fields) so old clients don't break.
- **Observability** — `OSLog` subsystems per layer; log status + error code, **never** PII/secrets/tokens.
- **Cancellation** — SwiftUI `.task` ties the request lifetime to the view; structured concurrency cancels in-flight work on disappear.
</details>

**What the interviewer is really testing in Part 5:** real-world API hygiene — typed errors, idempotency, token handling, snake_case/date edge cases — not "can you call `URLSession`".

---

<a name="part-6"></a>
## Part 6 — Database & Supabase

Supabase = **managed Postgres** + auto **PostgREST** API + **Auth (JWT)** + **Edge Functions (Deno)** + **Storage**. For an iOS architect it's "Firebase, but real SQL with Row-Level Security."

### 6.1 The schema & migration discipline

Ten ordered SQL migrations, each one concern — exactly how a team keeps a DB reviewable and reproducible:

```
0001 profiles_and_kyc      0006 notifications_and_audit
0002 accounts_and_transactions   0007 statements
0003 cards                 0008 indexes_and_constraints
0004 wealth                0009 rls_policies
0005 payments_and_mandates 0010 edge_function_rpcs
```
> Talking point: **money is stored in minor units** (integer paise/cents via `amount_minor`), never floats — mirrored on-device by `MoneyMinor`. Floating-point currency is an instant red flag.

### 6.2 Row-Level Security — the heart of the backend

Every user-data table has RLS **on** and owner-only policies. A query can only ever touch the caller's own rows, enforced by Postgres regardless of what the client sends.

```sql
-- 0009_rls_policies.sql — owner-only, keyed off the JWT's auth.uid()
alter table accounts enable row level security;

create policy addresses_owner_select on addresses
    for select using (auth.uid() = user_id);
create policy addresses_owner_insert on addresses
    for insert with check (auth.uid() = user_id);
```
> [`supabase/migrations/0009_rls_policies.sql`](../../supabase/migrations/0009_rls_policies.sql)

<details open>
<summary><b>▸ RLS patterns to name in the interview</b></summary>

- **`USING` vs `WITH CHECK`** — `USING` filters which rows you can *read/affect*; `WITH CHECK` validates rows you *write*. Insert needs `WITH CHECK (auth.uid() = user_id)` so you can't insert rows owned by someone else.
- **Per-table role design** — owner-only for user data; **public read** for `billers`/`offers`; **`service_role` insert, owner select** for `audit_events`/`notifications` (the user can't forge an audit row); **`service_role` only** for `idempotency_keys`.
- **Computed-server-side tables** — `portfolio_snapshots`, `balance_history`, `holding_price_history`: owner *select*, `service_role` *insert*. The client never writes derived financial data.
- **Why no `auth.uid()` default on `user_id`** — keeps inserts explicit; the client sets it (decoded from JWT `sub`) and `WITH CHECK` enforces it matches. Surprising-but-correct = senior signal.
</details>

### 6.3 Edge Functions = your trusted server tier

When logic must be **atomic, secret-holding, or untrusted-from-client**, it goes in a Deno Edge Function, not the app:

| Function | Why server-side |
|----------|-----------------|
| `transfer` | atomic debit/credit + idempotency (one Postgres txn via `execute_transfer` RPC) |
| `pay-bill` | balance + ledger atomicity |
| `ai-analyze` | the **AI provider key never ships in the app** — server holds it |
| `verify-app-attest` | attestation must be checked by a trusted party |
| `delete-account` | cascading deletes + compliance, service_role only |

```mermaid
flowchart LR
    APP[iOS app] -->|JWT + Idempotency-Key| EF[Edge Function]
    EF -->|service_role| RPC[atomic SQL RPC]
    RPC --> DB[(Postgres)]
    EF -.holds secrets.-> SECRET[AI key / service_role]
```

> The architecture principle: **the client is untrusted; anything requiring a secret or atomicity lives behind an Edge Function.** That's why `aiProvider` prefers `SupabaseAIProvider` (server-mediated) and only falls back to an on-device key when Supabase isn't configured ([`AppContainer.swift:449-466`](../FinVault/DI/AppContainer.swift#L449-L466)).

<details>
<summary><b>▸ Supabase / DB questions to expect</b></summary>

- **Supabase vs Firebase?** — Supabase = relational Postgres + SQL + RLS + open-source/portable; Firebase = NoSQL document store, easier real-time but weaker relational integrity. For money with strict ownership + transactions, relational + RLS wins.
- **How is auth wired to the DB?** — Supabase Auth issues a JWT; PostgREST runs each request *as* that user so `auth.uid()` in RLS = the caller. The iOS app just sends the bearer token.
- **Transactions across two rows?** — a `plpgsql` RPC (`execute_transfer`) wraps BEGIN/COMMIT; called via `rpc(...)` from the Edge Function.
- **Migrations strategy?** — ordered, single-concern, checked-in, with a dedicated `0008_indexes_and_constraints` (FKs, unique, check constraints) and `0009_rls`. Reproducible from zero.
- **N+1 / performance?** — PostgREST embedding (`select=*,transactions(*)`) + indexes; avoid per-row client fetches (that's what `LoadHomeSnapshotUseCase` aggregation prevents).
</details>

**What the interviewer is really testing in Part 6:** that you treat the backend as a security boundary (RLS + Edge Functions), use real SQL discipline (migrations, integer money, constraints), and know *where* logic belongs (client vs function vs RPC).

---

<a name="part-7"></a>
## Part 7 — Claude / AI in modern app development

Two angles interviewers (and your own roadmap) care about: **(A) AI features inside the product**, and **(B) AI as your development multiplier.** FinVault demonstrates both.

### 7.1 AI *in* the product — done the secure way

```mermaid
flowchart LR
    VM[PortfolioAIAnalysisViewModel] --> P{aiProvider}
    P -->|Supabase configured| SP[SupabaseAIProvider] --> EF[(ai-analyze Edge Fn)]
    P -->|fallback| PP[PerplexityProvider on-device]
    EF -.holds AI key.-> KEY[server secret]
```

- The AI key **never ships in the app** when Supabase is configured — calls route through the `ai-analyze` Edge Function. On-device `PerplexityProvider` is only a fallback ([`AppContainer.swift:449-466`](../FinVault/DI/AppContainer.swift#L449-L466)).
- AI is injected behind a protocol (`any AIProviding`) like every other dependency → swappable model/provider, testable with a stub.
- **The senior framing:** "AI features are just another untrusted-secret network call — same rules: server-mediated, protocol-injected, no key on device, validate/sandbox the output before it touches money."

### 7.2 AI as a *development* multiplier — how this repo is built

This project is developed with Claude Code using **reusable, project-specific automation** — exactly the "AI as 10x multiplier" story to tell:

| Mechanism | What it does | Why it saves tokens/time |
|-----------|--------------|--------------------------|
| **Skills** (`finvault-conventions`, `finvault-design-system`) | encode architecture rules, file templates, design tokens | Claude doesn't re-derive conventions each session — load once, apply |
| **Skills** (`/iOSSeniorHelp`, `/interview-prep`, `/ios-audit`) | specialized senior workflows on demand | one command vs re-explaining context |
| **Sub-agents** (`Explore`, `Plan`, `general-purpose`) | fan-out search / planning without polluting main context | parallel, isolated, cheap |
| **Memory** (`MEMORY.md`) | persists facts across sessions (backend strategy, env quirks) | no re-discovery; survives context resets |
| **Chunked work + TODO handoff** | each session does a slice, hands off a TODO | fits Pro-plan token budget |

<details>
<summary><b>▸ How to talk about AI-assisted development like an architect (not a vibe-coder)</b></summary>

- **You own the architecture; AI accelerates the typing.** Conventions live in a Skill so generated code matches the codebase, isn't bolted on.
- **Determinism + review still apply** — AI output goes through the same tests, security review, and `swiftlint` gate as hand-written code.
- **Context engineering is the skill** — Skills/Memory/sub-agents are how you keep a large codebase tractable for an LLM; this is the 2026 senior differentiator.
- **Guardrails** — never let AI touch secrets, never auto-merge to money paths without review, treat model output as untrusted input.
- **Cost awareness** — work in chunks, reuse cached context, offload search to sub-agents — the same engineering discipline as optimizing a build.
</details>

---

<a name="part-8"></a>
## Part 8 — Interview Q&A bank (rapid fire)

<details open>
<summary><b>▸ Architecture & Swift</b></summary>

- **Q: How do you keep a large app testable?** Protocol-only Domain + DI container; swap Live↔Mock at the boundary; pure sync use-case logic. *Proof:* `SubmitTransferUseCase.validate`.
- **Q: `struct` vs `class` decision?** Value semantics + `Sendable` for entities/data; reference + `actor` for shared mutable services. *Proof:* `Account`/`Money` are structs; `SupabaseREST` is an actor.
- **Q: `any` vs `some` vs generics?** `any` (existential) for runtime swap (repos); `some`/generics for compile-time-fixed hot paths. FinVault trades a little dispatch cost for swappability.
- **Q: Memory management gotchas?** `[weak self]` in escaping closures/Combine; structured concurrency `Task`s captured strongly but cancelled on view disappear; watch retain cycles in delegates/coordinators.
- **Q: How does `@Observable` improve perf?** Per-property dependency tracking → only views reading a changed property re-render.
</details>

<details>
<summary><b>▸ Concurrency</b></summary>

- **Q: Prevent data races without locks?** `actor` isolation + `Sendable` enforced by the compiler. *Proof:* `SupabaseREST`.
- **Q: `@MainActor` — where & why?** View models + DI container so UI mutations are main-thread; heavy work hops to actors/background.
- **Q: async/await vs Combine?** Request/response → async/await (house rule); streams/multicast → Combine/AsyncSequence.
- **Q: Cancellation story?** Cooperative; `.task{}` auto-cancels; check `Task.isCancelled` in loops; `try await` propagates `CancellationError`.
</details>

<details>
<summary><b>▸ Security</b></summary>

- **Q: Three states of data + your defense for each?** At rest (Keychain/CryptoKit/SecureStore), in transit (pinning/JWT/ATS), in use (biometric re-auth/App Attest/audit).
- **Q: Why re-auth per action, not just at login?** Limits blast radius of an unlocked, unattended device; compliance for money moves.
- **Q: What proves the request is from a real app build?** App Attest, verified on device *and* server.
- **Q: Where do real secrets live?** Server-side Edge Functions; the app only ships public anon keys.
- **Q: Client says balance is fine — do you trust it?** No. Server RPC re-checks under RLS; client validation is UX only.
</details>

<details>
<summary><b>▸ Networking & Backend</b></summary>

- **Q: Make a transfer safe under retries?** Idempotency-Key → server replays same result; atomic RPC; nonce in attested payload.
- **Q: Handle a flaky money write?** Never blind-retry a non-idempotent POST; use the idempotency key, bounded backoff, surface a typed error.
- **Q: RLS in one sentence?** Postgres filters every row by `auth.uid()` so a compromised client still only sees its own data.
- **Q: Where does business logic that spans two rows go?** A `plpgsql` RPC wrapped in a transaction, behind an Edge Function.
- **Q: How do you store money?** Integer minor units; never `Double`.
</details>

<details>
<summary><b>▸ Leadership / architect</b></summary>

- **Q: How do you migrate a backend incrementally?** FinVault: repo-by-repo Live/Mock swap behind one protocol — ship auth first, migrate 16 repos one at a time, app never breaks.
- **Q: How do you enforce conventions on a team?** Encoded rules (here: a Skill + lint + templates), PR review, a single DI seam so wiring is reviewable in one file.
- **Q: When would you adopt TCA / a DI framework / SwiftData?** When team size or feature complexity makes the manual approach the bottleneck — and you can measure it. Defaults stay simple until proven insufficient.
- **Q: What's your "v1 vs later" instinct?** Ship memory-cache + server-authoritative correctness now; durable offline store + advanced sync later. Name what you defer.
</details>

---

<a name="part-9"></a>
## Part 9 — TODO: topic-mastery checklist

Track your prep. ✅ = strongly covered by FinVault + this doc; 🟡 = present, deepen it; ⬜ = study/build before interview.

<details open>
<summary><b>▸ Core (must be airtight)</b></summary>

- [x] Clean Architecture + dependency rule ✅
- [x] MVVM + Coordinator, `@Observable` ✅
- [x] Manual DI container, Live/Mock/Cached swap ✅
- [x] Structured concurrency: actors, `@MainActor`, `Sendable` ✅
- [x] Typed error model (`VaultError`) ✅
- [x] Server-mediated money ops: atomicity + idempotency ✅
- [x] Security layers: Keychain, CryptoKit, biometrics, App Attest, pinning ✅
- [x] Supabase: PostgREST, RLS, Edge Functions, migrations ✅
</details>

<details>
<summary><b>▸ Deepen (present in repo — go one level lower)</b></summary>

- [ ] 🟡 **Keychain access-control flags** — write a sample with `SecAccessControl` + `.biometryCurrentSet`
- [ ] 🟡 **CryptoKit specifics** — be able to whiteboard `AES.GCM` seal/open + key rotation lifecycle
- [ ] 🟡 **Certificate pinning** — implement the `URLSessionDelegate` SPKI-hash check from memory; backup-pin story
- [ ] 🟡 **Token refresh** — single-flight refresh implementation around `accessTokenProvider`
- [ ] 🟡 **Pagination** — keyset vs offset, on `transactions`
- [ ] 🟡 **App Attest full handshake** — keygen → attest → assert → server verify
- [ ] 🟡 **Audit log immutability** — append-only enforcement (DB trigger / no update policy)
</details>

<details>
<summary><b>▸ Build / study (gaps to close before a senior fintech loop)</b></summary>

- [x] **Durable offline store** — SwiftData mirror + sync/conflict ✅ → [`INTERVIEW-offline-store.md`](./INTERVIEW-offline-store.md)
- [x] **Combine deep-dive** — operators, backpressure, `AsyncSequence` bridging ✅ → [`INTERVIEW-combine-uikit-interop.md`](./INTERVIEW-combine-uikit-interop.md)
- [x] **UIKit interop** — `UIViewControllerRepresentable`, when to drop to UIKit ✅ → [`INTERVIEW-combine-uikit-interop.md`](./INTERVIEW-combine-uikit-interop.md)
- [x] **Performance & Instruments** — Time Profiler, Allocations, hitches, launch ✅ → [`INTERVIEW-performance.md`](./INTERVIEW-performance.md)
- [x] **App lifecycle & background** — BGTaskScheduler, background URLSession, push ✅ → [`INTERVIEW-lifecycle-background.md`](./INTERVIEW-lifecycle-background.md)
- [x] **Modularization** — SPM packages, build-time scaling, boundary enforcement ✅ → [`INTERVIEW-modularization.md`](./INTERVIEW-modularization.md)
- [x] **CI/CD** — Fastlane, signing, TestFlight, build-time + security gates ✅ → [`INTERVIEW-cicd-release.md`](./INTERVIEW-cicd-release.md)
- [x] **Observability & rollout** — crash (MetricKit), feature flags, kill-switch, remote config ✅ → [`INTERVIEW-observability-rollout.md`](./INTERVIEW-observability-rollout.md)
- [x] **Accessibility & localization** — VoiceOver, Dynamic Type, RTL, String Catalog ✅ → [`INTERVIEW-accessibility-l10n.md`](./INTERVIEW-accessibility-l10n.md)
- [x] **System design reps** — 5 prompts through the Part 3 framework ✅ → [`INTERVIEW-systemdesign-reps.md`](./INTERVIEW-systemdesign-reps.md)
- [x] **Behavioral / leadership** — 8 STAR stories ✅ → [`INTERVIEW-behavioral-STAR.md`](./INTERVIEW-behavioral-STAR.md)
- [ ] ⬜ **Mock interview (full loop)** — live drill, do LAST after all study docs (Session 8)
</details>

---

## Appendix — source-of-truth map (where to go deeper)

| Topic | File |
|-------|------|
| DI / wiring | [`AppContainer.swift`](../FinVault/DI/AppContainer.swift) |
| Use case pattern | [`SubmitTransferUseCase.swift`](../FinVault/Domain/UseCases/SubmitTransferUseCase.swift) |
| Error model | [`VaultError.swift`](../FinVault/Domain/Errors/VaultError.swift) |
| Networking | [`SupabaseREST.swift`](../FinVault/Data/Networking/SupabaseREST.swift) |
| RLS | [`0009_rls_policies.sql`](../../supabase/migrations/0009_rls_policies.sql) |
| Server transfer | [`supabase/functions/transfer/index.ts`](../../supabase/functions/transfer/index.ts) |
| Existing deep docs | [`Documentation/01-Architecture/`](./01-Architecture/), [`07-Security/`](./07-Security/), [`08-Networking/`](./08-Networking/) |
| Conventions skill | [`.claude/skills/finvault-conventions/SKILL.md`](../../.claude/skills/finvault-conventions/SKILL.md) |

> **Study loop:** read a Part → open the linked file → explain it aloud as if to an interviewer → check yourself against the rapid-fire Q&A. Repeat until the FinVault paragraph (Part 0) flows without notes.
