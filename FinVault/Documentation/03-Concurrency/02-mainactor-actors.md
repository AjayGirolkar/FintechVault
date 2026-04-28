---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# @MainActor and actors

> **TL;DR** — Two isolation domains run the app. `@MainActor` owns every coordinator, every ViewModel, and the SwiftUI render loop — a single serial queue that is also the UI thread. `actor SecureStoreActor` owns the encrypted in-memory store — a separate serial queue, off the main thread. `Sendable` types cross between them. Nothing else runs concurrently inside this app, by design.

## Concept

An **actor** is a reference type whose state is serialized: only one task at a time touches its mutable storage. Calls into an actor from outside its isolation domain are `await` calls, because the runtime may need to suspend until the actor's queue is free.

`@MainActor` is the global actor whose serial queue is the main thread. Annotating `class C { … }` with `@MainActor` says: every method, every property access, and every closure captured from inside this class runs on the main thread. Calls *into* a `@MainActor` type from a non-main context are `await`-suspended.

Two consequences worth internalizing:

- **Actor reentrancy.** Inside `actor.foo()` you can `await` something else; while suspended, *another* call to `actor.bar()` can be serviced. The actor is not a recursive lock. Invariants must hold at every suspension point, not just between method calls.
- **Sendable boundary check.** A value passed in or out of an actor must be `Sendable`. The compiler enforces this in Swift 6 strict concurrency.

## Why it matters

- **No threading bugs in UI code.** A `@MainActor` ViewModel cannot be touched from a background thread without a compiler diagnostic. The classic "background callback wrote to `@Published` and crashed in `objc_release`" disappears.
- **Persistence safety without locks.** `SecureStoreActor` serializes reads and writes to the encrypted store. No `NSLock`, no GCD barrier, no `@synchronized`. The actor *is* the synchronization.
- **Cross-actor passes are visible.** Every `await` in user code is a potential thread hop. Code review surfaces them automatically.

## In FinVault

### `@MainActor` on the UI side

The coordinator is annotated:

```swift
@MainActor
final class AppCoordinator { … }
```

(See [`AppCoordinator.swift:5-6`](../../FinVault/FinVault/App/AppCoordinator.swift#L5-L6).) Every method on `AppCoordinator`, including `requireUnlock(resumeTo:)`, runs on the main thread. SwiftUI does not need to hop threads to read `coordinator.root` for rendering.

Same pattern on every ViewModel:

```swift
@Observable
@MainActor
final class HomeTabViewModel { … }
```

(See [`HomeTabViewModel.swift:5-7`](../../FinVault/FinVault/Features/HomeTab/HomeTabViewModel.swift#L5-L7).) `state` is mutated only from `@MainActor` contexts; SwiftUI re-reads it from the same actor.

When a use case throws back to the ViewModel, the `await` returns onto the main actor automatically — `state = .error(err)` is implicitly main-thread-safe.

### `actor` on the persistence side

```swift
actor SecureStoreActor {
    private var accounts: [Account] = []
    private var transactions: [UUID: [Transaction]] = [:]
    private var auditLog: [AuditEvent] = []
    private var isSeeded = false

    func applyTransfer(from source: UUID, to destination: UUID, amount: Money) throws { … }
    func appendTransaction(_ txn: Transaction) { … }
    func appendAudit(_ event: AuditEvent) { … }
    …
}
```

(See [`SecureStoreActor.swift`](../../FinVault/FinVault/Data/Persistence/SecureStoreActor.swift).) Mutating methods like `applyTransfer` and `appendTransaction` are serialized — two concurrent transfers cannot interleave a half-applied debit and credit. The compiler refuses to expose `accounts: [Account]` outside the actor without a copy, since arrays are values and a copy is safe.

All values stored — `Account`, `Transaction`, `AuditEvent`, `Money` — are `Sendable` `struct`s. They cross the actor boundary by copy.

### Cross-actor flow

A transfer flows like this:

1. View fires intent on `@MainActor` ViewModel.
2. ViewModel `await`s `SubmitTransferUseCase.execute(_:)` — the use case is a `Sendable` `struct` with no isolation, so it inherits the caller's `@MainActor` *unless* it hops.
3. The use case `await`s `accountsRepository.applyTransfer(…)`, which calls into `SecureStoreActor.applyTransfer(…)` — *this* is the cross-actor hop. The thread switches off main.
4. The actor finishes, returns; control returns to the `@MainActor` caller chain; the ViewModel sets `state = .loaded(...)`.

The actor hop is one explicit `await`. There is no implicit thread juggling.

### Reentrancy in practice

`SecureStoreActor.appendTransaction` does not `await` anything internally — it is non-reentrant by content. `SubmitTransferUseCase.execute` *does* await across re-auth, attestation, fetch, apply, append, audit — each `await` lets other tasks make progress on the actor in question. If a hypothetical `prepareForReauth()` ran concurrently and mutated state, you would have to reason about reentrancy. Today the actor's methods are short and atomic, so this stays simple.

### `Sendable` is what makes the picture work

`Money`, `Account`, `Transaction`, `AuditEvent`, `TransferRequest`, `TransferReceipt` — all `Sendable` `struct`s. They can be passed from a `@MainActor` ViewModel into the `SubmitTransferUseCase`, then into `SecureStoreActor`, with no compiler complaint and no defensive copy code, because `let` fields on `struct`s are inherently safe to share across isolation domains.

## Best practices observed

- **Annotate the type, not the method.** `@MainActor final class` is cleaner than per-method `@MainActor func`.
- **Mark every cross-boundary value `Sendable`** at definition site. Catching this later is a cascade.
- **Treat `await` as a thread hop in code review.** Each one is an opportunity for state to mutate, an opportunity for cancellation, and a place where invariants must hold.
- **Coordinators and ViewModels live on `@MainActor` only.** Do not be tempted to `nonisolated` them for "performance" — the cost of a main-thread access is irrelevant in UI code.

## Pitfalls

- **Reentrancy bugs.** Long-running actor methods that `await` inside their body invite races. Either keep methods short, or take a snapshot at entry, or guard the section with a state flag (rare).
- **`@MainActor` inheritance via closures.** A closure captured inside a `@MainActor` method is itself `@MainActor`. Passing it to a non-isolated API may fail to compile or may force a hop. Read the diagnostic carefully.
- **`actor` inside `@MainActor`.** `@MainActor actor X` is an error; the actor brings its own isolation. Pick one.
- **Storing non-Sendable closures across actor boundaries.** A captured reference can leak isolation. Check `@Sendable` on the closure parameter.

## TODO

- Confirm `actor SecureStoreActor` reentrancy assumptions when the audit-log replay path lands (currently `reEncryptAll()` is a no-op against the seal/open round-trip).
- Add a stress test that fires N concurrent `applyTransfer` and asserts a stable account total — actor isolation should make this trivially pass.

## See also

- [01-async-await.md](./01-async-await.md) — `await` semantics.
- [03-task-cancellation.md](./03-task-cancellation.md) — cooperative cancellation across actors.
- [01-Architecture/03-dependency-injection.md](../01-Architecture/03-dependency-injection.md) — `AppContainer` lazy-instantiates the `SecureStoreActor`.
