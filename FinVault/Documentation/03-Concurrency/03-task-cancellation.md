---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Task cancellation

> **TL;DR** — FinVault delegates almost all cancellation to SwiftUI's `.task { }` modifier, which automatically cancels its child task when the view disappears or the view's identity changes. ViewModels do not store `Task` references manually for screen-bound work. Long-running use cases should poll `Task.checkCancellation()` between phases — currently most do not, which is a backlog item. Unstructured `Task { }` inside coordinators is rare and short-lived.

## Concept

Swift's structured concurrency tracks parent → child task relationships and cancellation propagates downward:

- A parent task being cancelled cancels every child created by `async let` or `withTaskGroup`.
- A `Task { }` (unstructured) created inside an async function inherits the priority and actor of the enclosing context but is *not* a child — its lifetime is independent.
- Cancellation is **cooperative**: a cancelled task keeps running until it explicitly checks (`Task.checkCancellation()`) or hits a built-in suspension that throws on cancel (`URLSession.data(for:)`, `Task.sleep`, etc.).

SwiftUI integrates with this through the `.task { }` view modifier: it creates a task tied to the view's identity. When the view disappears, or its identity changes, the task is cancelled. This is the right primitive for "load this screen's data" because screens come and go.

## Why it matters

- **No leaks when a user back-navigates mid-load.** Without cancellation, a screen that started a 5-second fetch would keep running, hold the actor, and write stale state into a destroyed VM.
- **Deterministic teardown.** Snapshot tests and UI tests that drive navigation rapidly stay green.
- **Battery and network savings.** Network calls are short on a phone, but the principle compounds across screens.

## In FinVault

### `.task { }` on screen entry

The canonical pattern in views:

```swift
SomeScreen(viewModel: vm)
    .task { await vm.onAppear() }
```

`onAppear` calls into the ViewModel's `reload()`, which awaits the use case. If the user back-navigates while the await is in flight, SwiftUI cancels the task; the await throws `CancellationError` (or the suspension point returns early); the ViewModel's `state` write never happens because `state` is `@MainActor` and the task is gone.

Implication: `HomeTabViewModel.reload()` does not need to check `state` after the await — if it was cancelled, `state = .loaded(snapshot)` simply doesn't run.

### ViewModel intent methods

Most VM methods are short awaits:

```swift
func reload() async {
    state = .loading
    do {
        let snapshot = try await useCase.execute(now: Date())
        state = .loaded(snapshot)
    } catch let error as VaultError {
        state = .error(error)
    } catch {
        state = .error(.validation(.unknown))
    }
}
```

(See [`HomeTabViewModel.reload`](../../FinVault/FinVault/Features/HomeTab/HomeTabViewModel.swift#L82-L106).) No manual `Task` storage. Cancellation comes from the `.task` that called `reload()`.

### When a VM does need its own `Task`

[`SIPDetailViewModel`](../../FinVault/FinVault/Features/WealthTab/SIPDetailViewModel.swift) exposes a user-triggered `cancel()` (cancel the SIP itself, not the Task). Even there, the work is invoked synchronously from the user's tap — `await self.cancelUseCase.execute(...)` — and structured concurrency handles teardown if the screen exits during the await.

A VM should only store a `Task` reference when:

- The work outlives the screen on purpose (e.g. background sync that should not stop on dismiss).
- Two intents can race and the second must cancel the first.

Neither pattern exists in the current codebase. Adding a VM-owned `Task` would require also adding `deinit { task?.cancel() }` and reasoning about identity.

### `Task.checkCancellation()` — the gap

Long use cases (multi-step transfers, multi-fetch home snapshot) have natural cancellation points between phases. Today they do not call `Task.checkCancellation()`, which means a cancelled outer task will only stop at the next built-in suspension (the next `await` on a repository). For mock repositories that return synchronously, "the next built-in suspension" never arrives — the work runs to completion even after cancellation.

Recommended pattern:

```swift
func execute(_ request: TransferRequest) async throws -> TransferReceipt {
    try Task.checkCancellation()
    try await biometricAuthenticator.authenticate(...)

    try Task.checkCancellation()
    try await accountsRepository.applyTransfer(...)
    …
}
```

Tracked in ROADMAP P1.

### Unstructured `Task { }` in coordinators

```swift
Task { @MainActor in
    coordinator.requireUnlock(resumeTo: .tabs)
}
```

(See [`AppCoordinator.swift:188`](../../FinVault/FinVault/App/AppCoordinator.swift#L188).) This is fire-and-forget UI state mutation triggered by a delegate callback that is not async. The work is bounded to one method call; cancellation is not relevant.

Detached tasks (`Task.detached { }`) do not appear in the codebase. Good — they are rarely the right tool.

## Best practices observed

- **Hand cancellation to SwiftUI.** `.task { }` covers ~95% of what UI code needs.
- **No `Task` storage in the VM unless lifetime genuinely diverges from the view.**
- **Treat `await` as a cancellation point.** A try-await on a repo call may throw `CancellationError` — let it propagate.
- **`Task { @MainActor in … }` for short fire-and-forget hops back to UI** when called from a non-async delegate API.

## Pitfalls

- **`Task.detached` for "performance".** Detached tasks abandon caller priority. Almost always wrong on iOS.
- **Trying to cancel through a synchronous mock.** A pure-CPU mock that returns immediately gives the runtime no chance to honor cancellation. Add `Task.checkCancellation()` if the use case has multiple stages.
- **`for-await` over an infinite stream without explicit cancel.** A long-lived async sequence inside a `.task` *will* be cancelled on view exit because the iteration awaits. Inside an unstructured `Task { }` it will leak.
- **Catching `CancellationError`.** Swallowing it converts a clean teardown into a write to dead state. Re-throw or `return`.

## TODO

- ROADMAP P1 — add `Task.checkCancellation()` to multi-stage use cases (`SubmitTransferUseCase`, `LoadHomeSnapshotUseCase`, `LoadDashboardUseCase`).
- Consider adding `vm.task` storage with `deinit` cancellation for long-running background fetches once a real API lands.

## See also

- [01-async-await.md](./01-async-await.md) — structured concurrency primitives.
- [02-mainactor-actors.md](./02-mainactor-actors.md) — actor reentrancy at suspension points.
- [04-SwiftUI/01-observable-pattern.md](../04-SwiftUI/01-observable-pattern.md) — `@Observable` + `.task` lifecycle.
