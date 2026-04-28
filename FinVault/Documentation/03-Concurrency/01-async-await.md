---
status: stable
last-updated: 2026-04-27
covers: 848a2ce
---

# async / await

> **TL;DR** — Every use case is `async throws`. Repositories are `async throws`. Views call use cases inside SwiftUI `.task { }` modifiers, which automatically cancel on disappearance. There is no `DispatchQueue`, no completion handler, no Combine pipeline anywhere in the Domain or Data layers. Structured concurrency keeps lifetimes scoped to the awaiter and gives free cancellation propagation.

## Concept

`async` is a function attribute that introduces a suspension point — the function may yield the thread before returning. `await` is the call-site marker that names the suspension. `throws` composes orthogonally; `async throws` is "may suspend, may fail".

Two control-flow primitives matter:

- **`Task { … }`** — start an unstructured task. Survives the surrounding scope; you must hold or cancel it explicitly.
- **`async let`** — start a child task that runs in parallel with sibling work and is `await`-joined before the surrounding `async` function returns. Cancellation propagates from parent to child automatically. This is *structured* concurrency.

SwiftUI integrates with structured concurrency via `.task { }` — a view modifier that creates a child task scoped to the view's identity and cancels it when the view disappears or its identity changes.

## Why it matters

- **Sequential reads in async code look like sync code.** No callback pyramid, no `flatMap` chain.
- **Errors propagate.** `try await x()` carries through the same `throws` channel.
- **Cancellation is automatic.** The framework calls `Task.cancel()` for you when the awaiter goes away.
- **No threading bugs.** Actor isolation (next doc) makes thread-safety a compile-time concern, not a runtime gamble.

## In FinVault

### A canonical use case end-to-end

[`SubmitTransferUseCase.execute`](../../FinVault/FinVault/Domain/UseCases/SubmitTransferUseCase.swift#L49-L104) is the worked example. Reading from top to bottom:

```swift
func execute(_ request: TransferRequest) async throws -> TransferReceipt {
    // 1. Re-auth gate (suspending call into LAContext).
    do {
        try await biometricAuthenticator.authenticate(reason: "Authorize this transfer")
    } catch {
        try? await auditLog.append(…)         // log failure, ignore log error
        throw VaultError.transfer(.reauthRequired)
    }

    // 2. Best-effort device assertion (intentionally non-fatal).
    let payload = try JSONEncoder().encode(TransferAssertionPayload(request: request))
    _ = try? await appAttestService.assertion(for: payload)

    // 3. Fresh accounts read; validate inputs against current balance.
    let accounts = try await accountsRepository.fetchAccounts()
    try validate(request, accounts: accounts)

    // 4. Apply the mutation through the repository (which delegates to SecureStoreActor).
    do {
        try await accountsRepository.applyTransfer(from: …, to: …, amount: …)
    } catch {
        try? await auditLog.append(…)
        throw VaultError.transfer(.persistFailed)
    }

    // 5. Append a transaction, audit-log success, return the receipt.
    try await transactionsRepository.append(txn)
    try await auditLog.append(…)
    return receipt
}
```

Every `await` is sequential because each step depends on the previous one. There is no parallelism here on purpose — payment flows must run in order.

### Where `async let` would belong (and currently does not)

[`LoadHomeSnapshotUseCase`](../../FinVault/FinVault/Domain/UseCases/LoadHomeSnapshotUseCase.swift) is the screen that fans out: greeting, accounts, upcoming bills, recent payees, offers — five independent fetches. The current implementation calls them sequentially. Replacing with `async let` would cut load latency to `max(t_i)` instead of `Σ t_i`. Tracked in ROADMAP.

Sketch:

```swift
async let greeting   = greetingsRepository.fetch(for: now)
async let accounts   = accountsRepository.fetchAccounts()
async let upcoming   = billersRepository.upcomingBills()
async let payees     = beneficiariesRepository.recent()
async let offers     = offersRepository.current()

return HomeSnapshot(
    greeting: try await greeting,
    accounts: try await accounts,
    …
)
```

The `try await` on each `async let` joins it; cancellation of the parent cancels all children.

### `Task { }` for fire-and-forget

The coordinator uses unstructured `Task` for navigation side-effects:

```swift
Task { @MainActor in
    coordinator.requireUnlock(resumeTo: .tabs)
}
```

(In [`AppCoordinator.swift:188`](../../FinVault/FinVault/App/AppCoordinator.swift#L188).) This is acceptable because the work is bounded and writes to `@MainActor`-isolated state; the `@MainActor` annotation re-establishes isolation after the actor hop.

### Repositories: `async throws` everywhere

Every repository protocol is `async throws`-shaped, even though all current implementations are mocks that return synchronously. This keeps the Domain layer free of "is this real or mock?" branching when a real impl finally needs to hit the network.

Example:

```swift
protocol AccountsRepositorying: Sendable {
    func fetchAccounts() async throws -> [Account]
    func applyTransfer(from: UUID, to: UUID, amount: Money) async throws
    …
}
```

## Best practices observed

- **`async throws` from the start.** Even mock repositories declare `async throws`. Promoting to a real network call later is signature-compatible.
- **One `Task` per intent, no manual storage.** ViewModel intent methods call `useCase.execute()` directly inside an `async` body that is invoked from a SwiftUI `.task { }`. The view modifier handles cancellation. (See `HomeTabViewModel.reload()` invoked from `.task { await viewModel.onAppear() }`.)
- **`try?` for non-critical logging awaits** so a logging failure cannot mask the upstream cause.
- **No `DispatchQueue.main.async` anywhere.** Use `@MainActor` or `MainActor.run { }` if hopping back is genuinely required; usually it is not, because the awaiter is already on `@MainActor`.

## Pitfalls

- **Sequential awaits where parallelism is correct.** `try await a(); try await b()` runs serially. If `a` and `b` are independent, prefer `async let`.
- **Detached `Task.detached { }`.** Loses the priority and actor context of the caller. Use only when you genuinely need to escape isolation, and document why.
- **Awaiting inside `for` loops.** `for x in xs { try await op(x) }` is serial. Use `withTaskGroup` for bounded concurrency or `async let` for known fan-out.
- **Forgetting `try await` on a `Result`-returning helper.** Mixed `Result` and `throws` in the same function body produces awkward nested unwrapping. Pick one — FinVault picks `throws`.

## TODO

- ROADMAP P1 — convert `LoadHomeSnapshotUseCase` to `async let` fan-out.
- Add `Task.checkCancellation()` calls inside long use cases (e.g. wealth `LoadPortfolioUseCase`) for explicit cooperative cancellation points.

## See also

- [02-mainactor-actors.md](./02-mainactor-actors.md) — actor isolation, `@MainActor`.
- [03-task-cancellation.md](./03-task-cancellation.md) — `.task` lifecycle and manual `Task` cancellation.
- [02-Swift-Language/02-error-handling.md](../02-Swift-Language/02-error-handling.md) — typed-error throw.
