---
title: Interview Prep — Concurrency + Swift Internals (code-level)
companion: INTERVIEW-PREP-iOS-Architecture.md
roadmap-session: 3
status: active
last-updated: 2026-06-09
---

# Concurrency + Swift Internals — whiteboard-ready

Closes the depth gap below "I use actors." Every topic: **what it is → FinVault proof → gotcha → trick-Q answer.** Grounded in three real files:

| File | Type | Concurrency property it teaches |
|---|---|---|
| `Data/Networking/SupabaseREST.swift` | `actor` | **Reentrant** — `await` inside methods opens suspension windows |
| `iOSKit CacheKit/CacheStore.swift` | `actor` wrapping SwiftData `ModelContext` | **Atomic** — mutating methods have *no* `await`; actor protects a non-Sendable resource |
| `Data/Cache/CachedTransactionsRepository.swift` | `struct` (Sendable) | Composes two actors; offline fallback + write-through invalidation |

The spine of the whole doc: **SupabaseREST suspends (reentrant), CacheStore does not (atomic).** Most actor questions reduce to "is there an `await` in the critical section?"

---

## 1. Actor reentrancy & data-race proofs

**What an actor guarantees:** mutually-exclusive access to its *isolated stored state*. Only one task runs actor code *at a time*. It does **not** hold that exclusion across an `await`.

**Reentrancy:** at every `await` inside an actor method the actor is *released* — it may run other queued calls before resuming. Anything you read before the `await` can be stale after it.

### FinVault proof — why SupabaseREST is reentrant but still safe
`SupabaseREST.send(...)` suspends twice:

```swift
await applyAuthHeaders(to: &req)        // suspension 1 (awaits token provider)
let (data, response) = try await session.data(for: req)   // suspension 2
```

Between those, the actor runs other calls. It is safe **only because it has no mutable stored state** — every property is a `let` (baseURL, anonKey, session, decoder…). There is no invariant to corrupt across the gap. Reentrancy-safe *by design, not by accident*.

### Contrast — why CacheStore is atomic
`CacheStore.save` does check-then-act:

```swift
public func save<T: Encodable>(_ value: T, forKey key: String) throws {
    let data = try CacheCodec.encode(value)
    if let existing = try fetchEntry(key: key) {   // CHECK
        existing.payload = data
    } else {
        context.insert(CacheEntry(key: key, ...))   // ACT
    }
    try context.save()
}
```

No `await` anywhere in the body → the whole method is one atomic critical section. Two concurrent `save(forKey: "x")` calls **cannot** interleave; the first runs to completion before the second starts. **If `fetchEntry` were `async`** (a suspension between CHECK and ACT), two callers could both see `nil` and both `insert` → duplicate rows. The safety comes from the *absence of suspension*, not from it being an actor.

### Data-race proof
`ModelContext` is **not Sendable** and is single-thread-affine. The actor is the *only* thing that touches it, and never hands it out → zero data race on the context. Hand `context` across the actor boundary and you reintroduce the race the actor existed to remove.

**Trick-Q — "Actors prevent data races *and* deadlocks, right?"**
Data races on isolated state: yes. Deadlocks: reentrancy exists *specifically* to avoid them (an actor never blocks waiting on itself). But reentrancy lets you keep *logical/high-level* races — broken invariants across an `await`. "Race-free" means low-level memory safety, not correctness.

**Trick-Q — "You `await` mid-method, then read `self.count`. Same value as before the await?"**
Not guaranteed. Other tasks may have mutated it during the suspension. Re-read after the await; don't cache across it. Snapshot *before* and validate *after* if you need an invariant.

---

## 2. Sendable checking

**Sendable** = a type safe to pass across isolation/concurrency domains. Value types whose members are all Sendable conform automatically. Classes must be `final` with immutable Sendable stored properties, or `@unchecked Sendable` with manual proof (e.g. lock-guarded).

### FinVault proofs
- `select<T: Decodable & Sendable>` / `insert<Body: Encodable & Sendable>` — any DTO crossing *into* the actor must be Sendable, so the compiler knows it's safe to move across the hop.
- `accessTokenProvider: (@Sendable () async throws -> String?)?` — a closure **stored in the actor** and invoked from arbitrary contexts. `@Sendable` forbids it from capturing mutable non-isolated state, which would be a race on every call.
- `CacheStore` wraps `ModelContext` precisely *because* the context is **not Sendable** — the actor is the Sendable box around a non-Sendable resource.
- `CachedTransactionsRepository` is a `struct` whose members are two actor references. **Actors are implicitly Sendable** (all their state is serialized), so the struct is Sendable → it can be shared across tasks freely.

**Gotcha — `@unchecked Sendable`:** an escape hatch that turns the compiler check off. Only valid when you enforce safety yourself (a lock, an immutable-after-init invariant). Wrong use = silent data race the compiler *would* have caught.

**Trick-Q — "Why `@Sendable` on `accessTokenProvider` and not the DTOs?"**
DTOs use the `& Sendable` *constraint* (the value moves once). The closure is *stored and re-invoked concurrently* — `@Sendable` constrains its *captures*, a different guarantee. The closure is also `async` + escaping.

**Trick-Q — "Is an `actor` type Sendable?"**
Yes, implicitly. Its *reference* crosses boundaries safely because every access to its mutable state is serialized through the actor.

---

## 3. @MainActor hops

`@MainActor` = isolated to the main thread/executor. FinVault ViewModels are `@MainActor`; `SupabaseREST` / `CacheStore` are their *own* actors; pure helpers are `nonisolated`.

Each `await repo.foo()` from a `@MainActor` ViewModel is a **hop off main → run on the repo's executor → hop back to main** to resume. `@Published`/`@Observable` mutations after the `await` land back on main automatically — no `DispatchQueue.main.async`.

### FinVault flow
```
ViewModel(@MainActor) --await--> CachedTransactionsRepo(struct, nonisolated)
                                   --await--> CacheStore/REST(actor): network + decode
ViewModel <--hop back to main-- assign @Published   // UI-safe, no manual dispatch
```

**Gotchas:**
- `await` is *both* a potential suspension *and* a possible thread hop — combine with reentrancy: state can change during the hop.
- Marking an entire class `@MainActor` makes *every* method main-isolated. Heavy JSON decode then runs on main → hitches. Keep heavy work in actors / `nonisolated`. (FinVault decodes inside `SupabaseREST`, not the VM, for this reason.)
- `nonisolated` opts a member out of isolation — e.g. `SupabaseREST.iso8601(_:)` is a `static` pure function with no actor state, so it needn't pay the hop.

**Trick-Q — "Does `await` always switch threads?"**
No. It switches only if the callee's executor differs. `@MainActor` awaiting another `@MainActor` method stays on main. A `@MainActor` VM awaiting an `actor` method hops.

**Trick-Q — "You set a `@Published` (main-isolated) property from inside `SupabaseREST`. Compiles?"**
No. The property is main-isolated; the actor is not. You must `await MainActor.run { ... }` or call a `@MainActor` method to cross back.

---

## 4. Task cancellation & priority

**Cooperative cancellation:** cancelling a task only *sets a flag*. Your code must observe it — `Task.isCancelled` or `try Task.checkCancellation()`. `URLSession.data(for:)` is cancellation-aware and throws `URLError.cancelled`.

### FinVault flow
A View's `.task { await vm.load() }` calls down into `cached.transactions(...)`. When the view disappears SwiftUI cancels that task; the in-flight `session.data(for:)` throws cancelled, which propagates up structured children automatically.

**Gotchas:**
- `try?` **swallows `CancellationError`.** In `CachedTransactionsRepository`, `try? await cache.save(result, forKey: key)` is fine — caching is best-effort. But `try? await` around *real* work hides cancellation and makes a task uncancellable in practice.
- The offline path is precise: `catch where error.isNetworkOffline` checks only `URLError` offline codes. `URLError.cancelled` is **not** in that set → a cancelled request correctly *rethrows* instead of being masked as "offline" and served stale cache.

**Priority:** `.high/.userInitiated/.utility/.background`; the runtime does priority *escalation* (a high-priority awaiter boosts a low task it depends on). Never rely on priority for *correctness/ordering* — it's a scheduling hint.

**Trick-Q — "Cancelling a Task stops it immediately?"**
No. Cooperative. A tight synchronous loop with no `isCancelled`/`checkCancellation` runs to completion regardless.

**Trick-Q — "Does `Task.detached` inherit cancellation from the enclosing task?"**
No. Detached inherits nothing — not cancellation, not priority, not actor context. You hold its handle and cancel it yourself.

---

## 5. async let vs TaskGroup

| | `async let` | `withThrowingTaskGroup` |
|---|---|---|
| Child count | Fixed, known at compile time | Dynamic N at runtime |
| Result types | Heterogeneous | Homogeneous (one element type) |
| Use when | "Fetch A and B and C in parallel" | "Fetch one per item in a list" |

### FinVault
Home loads independent resources concurrently:
```swift
async let accounts = repo.accounts()
async let cards    = repo.cards()
let (a, c) = try await (accounts, cards)   // both ran in parallel
```
Loading transactions for N accounts → dynamic fan-out:
```swift
try await withThrowingTaskGroup(of: [Transaction].self) { group in
    for id in accountIDs { group.addTask { try await repo.transactions(for: id, limit: 20) } }
    var all: [Transaction] = []
    for try await chunk in group { all += chunk }   // completion order!
    return all
}
```

**Gotchas:**
- `async let` children start **eagerly** at the declaration line, not at the `await`. If you never await them they're auto-cancelled (and awaited) at scope exit.
- In a *throwing* group, when one child throws the rest are auto-cancelled — but you must still drain the group (the `for try await`) for it to unwind.

**Trick-Q — "An `async let` you never `await` — does it run?"**
It *starts* immediately, but is implicitly cancelled and awaited when the scope ends. Side effects may partially happen; don't rely on it.

**Trick-Q — "What order does a TaskGroup yield results?"**
Completion order, not submission order. Sort/keyed-collect if you need deterministic order.

---

## 6. Structured vs unstructured concurrency

**Structured** (`async let`, task groups, and the body of an `async` function): lifetimes nest inside a scope; cancellation, errors, and priority propagate automatically; the parent cannot return until children finish.

**Unstructured:**
- `Task { }` — inherits actor context + priority of the spawn site, but is **not** cancelled when the enclosing scope returns. You manage its lifetime.
- `Task.detached { }` — inherits *nothing*.

### FinVault
- A View's `.task { }` modifier is lifetime-bound to the view — SwiftUI cancels it on disappear (structured-like).
- A fire-and-forget `Task { await analytics.log(...) }` inside a VM is **unstructured** — it outlives the function, so you store the handle and cancel in `deinit` if it touches `self`.

**Gotcha:** `Task { }` captures `self` **strongly** by default. In a VM that's a retain window until the task completes — cancel in `deinit` or capture `[weak self]`.

**Trick-Q — "Is `Task { }` cancelled when the function that created it returns?"**
No — it's unstructured and outlives the scope. Only *structured* children (async let / group) are bound to the scope.

---

## 7. GCD → async/await migration

| GCD | async/await |
|---|---|
| `DispatchQueue.main.async` | `@MainActor` / `await MainActor.run` |
| Serial queue used as a lock | an `actor` |
| Completion handler | `async` via `withCheckedThrowingContinuation` |
| `DispatchGroup` / `concurrentPerform` | `TaskGroup` |
| `DispatchSemaphore` to gate | don't block threads — actor / continuation / `AsyncStream` |

### FinVault
`SupabaseREST` *is* the migration: an `actor` replaces the serial-queue-guarded networking class GCD would force, and `accessTokenProvider` is an **async closure** where GCD would pass a completion handler.

Bridging a legacy callback:
```swift
func token() async throws -> String {
    try await withCheckedThrowingContinuation { cont in
        legacyFetchToken { result in cont.resume(with: result) }   // resume EXACTLY once
    }
}
```

**Gotchas:**
- A continuation must resume **exactly once** — twice traps (checked) / is UB (unsafe); zero leaks the task forever. Guard every callback branch (success *and* error *and* "nothing called back").
- Never `DispatchSemaphore.wait()` inside an async function — it blocks a cooperative-pool thread and can deadlock the whole pool.

**Trick-Q — "How do you replace a `DispatchSemaphore` that limited concurrency to N?"**
Not by blocking. Use a TaskGroup that only keeps N children in flight, or an actor-based token/limiter. Blocking a structured-concurrency thread starves the fixed-size cooperative pool.

---

## 8. ARC — retain cycles, weak/unowned, capture lists, escaping

**ARC:** each class instance has a retain count; `deinit` fires at zero. A **cycle** = two strong references reaching each other → count never hits zero → leak.

**Classic sources:**
- A stored/escaping closure that captures `self` strongly while `self` also owns the closure (Combine `sink`, `NotificationCenter`, completion handlers).
- Parent ↔ child both strong (Coordinator pattern: the child coordinator must hold its parent **weakly**).

**Escaping closures** outlive the call, so they're *stored* → default-strong captures → cycle risk.
FinVault's `accessTokenProvider` is `@escaping` (stored in the actor) but captures the *session/auth layer*, **not a ViewModel `self`** → no VM cycle. That's the deliberate design: keep escaping closures free of view-layer `self`.

**weak vs unowned:**
- `weak` → optional, auto-nils on dealloc, always safe. Default choice.
- `unowned` → non-optional, **crashes** if accessed after the referent is gone. Use *only* when the referent is guaranteed to outlive the closure.

**Capture list:**
```swift
.task { [weak self] in
    guard let self else { return }
    await self.load()
}
```

**Trick-Q — "Does async/await remove retain-cycle risk?"**
No. A stored `Task { await self.work() }` captures `self` strongly and keeps the VM alive until the task completes — a long task is a leak window. Use `[weak self]` or cancel the task in `deinit`.

**Trick-Q — "weak or unowned for a `delegate`?"**
`weak`. A delegate's lifetime is independent and may end first; `unowned` would crash. Reserve `unowned` for a back-reference whose owner is *guaranteed* longer-lived (e.g. child→parent where parent owns child).

**Trick-Q — "Can value types (structs) form a retain cycle?"**
Not by themselves. But a struct holding a closure that captures a *class* which (transitively) owns that closure can — the cycle is among the reference types, the struct just carries it.

---

## 9. Rapid-fire trick bank

- **Two awaits in an actor method — atomic between them?** No. Reentrancy: other calls run during each suspension.
- **`MainActor.run` vs `@MainActor` func?** Same isolation; `run` is an inline hop for a small block, the attribute isolates the whole declaration.
- **`@Published` mutated off main — crash or compile error?** Compile error if the type is `@MainActor`-isolated; otherwise a runtime "publishing from background" purple warning + possible UI corruption.
- **Does `Task.sleep` block the thread?** No — it suspends the task and frees the thread (unlike `Thread.sleep`).
- **`nonisolated` on an actor method — what can it touch?** Only `let`/Sendable/immutable members; not the actor's mutable isolated state.
- **`async let` ordering vs `await` ordering?** `async let` runs children concurrently; chained `await`s run sequentially.
- **Global actor vs actor?** Global actor (`@MainActor`) isolates *many* declarations to one shared executor; an `actor` instance has its *own* executor per instance.
- **Why `final` for a `Sendable` class?** Subclasses could add mutable non-Sendable state and break the guarantee.

---

## Self-check (close the gap)
You can now answer, from FinVault code: (1) *why* SupabaseREST is reentrancy-safe and CacheStore atomic; (2) where `@Sendable`/`& Sendable` appear and why; (3) the MainActor hop path on a screen load; (4) why the offline `catch` doesn't swallow cancellation; (5) async let vs TaskGroup for Home fan-out; (6) the retain-cycle risk in `Task {}`/escaping closures and why `accessTokenProvider` is safe.
