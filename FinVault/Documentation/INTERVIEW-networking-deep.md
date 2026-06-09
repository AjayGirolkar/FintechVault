---
title: Networking Hardening — Deep Dive (Whiteboard Pack)
companion: INTERVIEW-PREP-iOS-Architecture.md
status: active
last-updated: 2026-06-09
---

# FinVault — Networking Hardening (Whiteboard Pack)

Interview-ready. Each pattern: a ≤20-line snippet you can write from memory, **Why** (sell the design), **When NOT to use it** (the senior signal). Grounded in the real code:
`Data/Networking/SupabaseREST.swift` (actor PostgREST client) and `Data/Networking/SupabaseAuthSession.swift` (GoTrue JWT session).

**State of the code today (say this out loud, it's the hook):**

| Gap | Where | Risk |
|---|---|---|
| No single-flight on refresh | `SupabaseAuthSession.currentAccessToken()` | actor reentrancy → N parallel refreshes → rotating refresh token consumed → spurious sign-out |
| `RetryPolicy` exists but unwired | `Data/Networking/RetryPolicy.swift` | no transient-error retry anywhere |
| No jitter | `RetryPolicy.delay(for:)` | thundering herd under load |
| No idempotency gate | retry layer absent | retrying a transfer POST could double-charge |
| Offset-free paging only | `SupabaseREST.select(query:)` | no cursor paging on `transactions` |

---

## 1. Single-flight token refresh

```swift
private var refreshTask: Task<String?, Error>?          // the in-flight leader, if any

func currentAccessToken() async throws -> String? {
    if let token = accessToken, let exp = expiresAt,
       exp.timeIntervalSinceNow > Self.expiryGuard {     // fast path: no await, no race
        return token
    }
    if let inflight = refreshTask {                       // a refresh is already running…
        return try await inflight.value                   // …join it, don't start a second
    }
    let task = Task { try await self.performRefresh() }   // become the leader
    refreshTask = task
    defer { refreshTask = nil }                           // clear after everyone resumes
    return try await task.value
}
```

**Why.** An `actor` guarantees no interleaving *between* awaits, **not across them**. In today's `currentAccessToken()`, callers A/B/C all pass the stale-token check, each hit `await requestToken(...)`, and the suspension lets all three through → **three** network refreshes. Supabase **rotates** refresh tokens, so refresh #2 and #3 present an already-consumed token → 400 → `clearTokens()` → the user is silently signed out. Coalescing onto one `Task` means one network call; all callers `await` the same value. This is *the* canonical "actors aren't a magic mutex" answer.

**When NOT to use it.** Don't single-flight independent **reads** — collapsing two GETs that could've run in parallel just adds latency for zero safety. Don't key the shared task globally across **identities** (one cached refresh Task leaking a token between users). And mind cancellation: if the leader's `Task` inherits a follower's cancellation, one caller walking away signs everyone out — detach the refresh from caller lifetime (see §5).

---

## 2. Exponential backoff + jitter (idempotent-only)

```swift
func withRetry<T: Sendable>(_ method: HTTPMethod,
                            policy: RetryPolicy = .default,
                            _ work: @Sendable () async throws -> T) async throws -> T {
    for attempt in 1...policy.maxAttempts {
        do { return try await work() }
        catch {
            guard method.isIdempotent,                       // GET/PUT/DELETE only
                  attempt < policy.maxAttempts,
                  Self.isTransient(error) else { throw error } // 408/429/5xx, timeouts
            let cap = min(policy.baseDelay * pow(2, Double(attempt - 1)), policy.maxDelay)
            try await Task.sleep(for: .seconds(.random(in: 0...cap)))  // FULL jitter
        }
    }
    fatalError("unreachable — loop returns or throws")
}
```

**Why.** Backoff thins load on a struggling server (`0.3 → 0.6 → 1.2 …`); **full jitter** (`random(0...cap)`) de-synchronizes a client fleet so they don't all retry on the same tick — the thundering-herd fix FinVault's deterministic `RetryPolicy` is missing. Gating on `isIdempotent` means a retried request can't double-apply: re-sending a GET is free, re-sending a transfer is a double charge.

**When NOT to use it.** Never auto-retry a non-idempotent write **without a server idempotency key** — FinVault already has the escape hatch: `invokeFunction(_:body:idempotencyKey:)`. With the key set, a transfer POST is safe to retry; without it, propagate and let the user re-initiate. Don't retry plain 4xx (the request is malformed — retrying just burns battery). Don't stack retry at multiple layers (client + repo + use case) — the delays multiply into minutes.

---

## 3. Keyset (cursor) pagination on transactions

```swift
func pageTransactions(after cursor: TxnCursor?, limit: Int = 50) async throws -> [TransactionDTO] {
    var query: [(String, String)] = [
        ("select", "*"),
        ("order", "created_at.desc,id.desc"),    // stable sort + unique tiebreak
        ("limit", String(limit))
    ]
    if let cursor {                              // keyset row-anchor, NOT offset
        query.append(("or",
          "(created_at.lt.\(cursor.createdAt),and(created_at.eq.\(cursor.createdAt),id.lt.\(cursor.id)))"))
    }
    return try await rest.select(from: "transactions", query: query)
}
// next cursor = (lastRow.createdAt, lastRow.id)
```

**Why.** Keyset pages off the **last row's sort key**, not a numeric offset. `OFFSET 10000` makes Postgres scan+discard 10k rows every page — O(n), and it gets *slower* the further you scroll. Keyset is an index range-scan: O(log n), constant cost per page. It's also **stable under inserts** — when fresh transactions land at the top, an offset page shifts and duplicates rows; a cursor is anchored to a real row. Tiebreak on `id` because `created_at` isn't unique.

**When NOT to use it.** You need random page access ("jump to page 50") or a total count — keyset only walks forward/back from a cursor, so use offset/limit there. Small bounded lists (a few hundred rows) don't justify the cursor plumbing. And the sort key must be **immutable + unique-with-tiebreak** — paginating on a mutable column (e.g. `amount`) corrupts the walk the moment a row's value changes mid-scroll.

---

## 4. `Retry-After` handling

```swift
static func retryDelay(from response: HTTPURLResponse,
                       fallback: TimeInterval,
                       cap: TimeInterval = 60) -> TimeInterval {
    guard let raw = response.value(forHTTPHeaderField: "Retry-After") else { return fallback }
    if let secs = Double(raw) {                              // form 1: delta-seconds
        return min(secs, cap)
    }
    if let date = Self.httpDateFormatter.date(from: raw) {   // form 2: HTTP-date
        return min(max(0, date.timeIntervalSinceNow), cap)
    }
    return fallback
}
// on 429 / 503:  let wait = retryDelay(from: http, fallback: jitteredBackoff)
```

**Why.** A 429 (rate-limited) or 503 (unavailable) often carries `Retry-After` telling you **exactly** when to come back. Honoring it cooperates with the server's rate limiter instead of hammering it, and it **overrides** your computed backoff — the server knows its own recovery window better than your guess. Handle both wire forms: integer seconds *and* an HTTP-date.

**When NOT to use it.** Don't blindly trust an unbounded value — a buggy/hostile `Retry-After: 86400` shouldn't freeze the app; **clamp to a sane max**. Don't add jitter on top of an explicit `Retry-After` — it's an instruction, not an estimate. And it's absent on errors that don't carry it (timeouts, connection lost) — fall back to computed backoff there.

---

## 5. Request cancellation

```swift
// Structured: siblings cancel each other on first throw.
func loadDashboard() async throws -> Dashboard {
    try Task.checkCancellation()                            // bail before doing work
    async let accounts = rest.select(from: "accounts")
    async let recent   = rest.select(from: "transactions", query: page)
    return try await Dashboard(accounts: accounts, recent: recent)
}

// Lifetime: tie the task to the view, cancel on disappear.
private var loadTask: Task<Void, Never>?
func onAppear()    { loadTask = Task { await viewModel.load() } }
func onDisappear() { loadTask?.cancel() }                  // frees socket + pending decode
```

**Why.** `URLSession.data(for:)` is **cancellation-aware** — cancelling the `Task` throws `URLError(.cancelled)` and tears down the socket, so a user swiping away stops burning bandwidth/CPU on a response nobody will read. `async let` gives structured cancellation for free: one child throwing auto-cancels its sibling. (SwiftUI's `.task {}` modifier does the `onAppear`/`onDisappear` wiring for you.)

**When NOT to use it.** Don't cancel an in-flight **write** you want to land — killing a transfer POST mid-flight leaves you unsure whether the server applied it (precisely why §1's refresh must be detached from caller lifetime: a follower bailing must not cancel the shared refresh). Don't surface `URLError(.cancelled)` as a real error — swallow it, it's user intent. And cooperative cancellation needs a suspension point — inside a tight non-`await` loop the Task never observes the flag, so add `try Task.checkCancellation()`.

---

## 30-second recap (rapid-fire)

- **Refresh:** actor ≠ single-flight (reentrancy). Coalesce onto one `Task`; rotating refresh tokens make parallel refresh a sign-out bug.
- **Retry:** exponential **+ full jitter**, transient-only, **idempotent-only** (or a server idempotency key).
- **Paging:** keyset > offset — O(log n), stable under inserts; needs immutable unique sort key.
- **Retry-After:** honor + **clamp**; overrides your backoff; two wire formats.
- **Cancel:** `URLSession` is cancel-aware; `async let` cancels siblings; never cancel a write mid-flight; swallow `.cancelled`.

## See also
- [08-Networking/02-retry-policy.md](./08-Networking/02-retry-policy.md) — the real `RetryPolicy` value type + its TODOs.
- [08-Networking/01-pinned-url-session.md](./08-Networking/01-pinned-url-session.md) — the pinned `URLSession` this would ride on.
- [INTERVIEW-PREP-iOS-Architecture.md](./INTERVIEW-PREP-iOS-Architecture.md) — Part 5 (Networking).
