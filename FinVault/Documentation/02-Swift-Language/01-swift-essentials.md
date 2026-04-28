---
status: stable
last-updated: 2026-04-27
covers: 848a2ce
---

# Swift Essentials in FinVault

> **TL;DR** — Domain models are `struct` + `Sendable`. Repositories and use cases are `protocol`s injected as `any P`. Views and tight loops favor `some P`. Generics are used sparingly — almost everywhere FinVault wires dependencies via existentials, since the protocol set is small and dispatch cost is irrelevant on a UI thread. Value vs. reference, `any` vs. `some`, and `Sendable` together explain ~90% of how the codebase composes.

## Concept

### Value vs. reference

- **Value types** (`struct`, `enum`) — copy on assignment, equatable by content, no shared state. Used for: domain entities ([`Money`](../../FinVault/FinVault/Shared/Money.swift), [`Account`](../../FinVault/FinVault/Domain/Entities/Account.swift), [`Transaction`](../../FinVault/FinVault/Domain/Entities/Transaction.swift)), error trees ([`VaultError`](../../FinVault/FinVault/Domain/Errors/VaultError.swift)), DTOs (`TransferRequest`, `TransferReceipt`).
- **Reference types** (`class`) — shared identity, mutated through references. Used for: coordinators (long-lived UI navigators), ViewModels (need identity to live across view re-renders), the `AppContainer` (single owner of factories), the `SecureStoreActor` (an `actor` is a reference type).

Rule: if removing identity changes nothing, use a struct.

### `any P` vs. `some P`

- **`any P`** is an existential — a box around any conforming type, with dynamic dispatch. Use it when:
  - The type must be stored in a property whose concrete type can vary or change later (DI containers, factories).
  - You need a heterogeneous collection.
- **`some P`** is an opaque type — the compiler picks one concrete type, dispatch is static. Use it when:
  - A function returns a value whose concrete type the caller does not need to know (`var body: some View`).
  - You want generic-style performance without naming the type parameter.

In FinVault, ViewModel and use-case dependencies are typed `any` because they are stored on the heap and may differ between Mock and real impls (see [`SubmitTransferUseCase`](../../FinVault/FinVault/Domain/UseCases/SubmitTransferUseCase.swift#L21-L27)). View bodies use `some View`.

### Protocols + protocol witness tables

Each `any P` use site goes through a witness table — one indirect call per method. On a phone CPU at UI scale this is invisible. The advantage is substitution: launch-arg flags swap real implementations for stubs without recompiling, and tests inject Mocks (`MockAccountsRepository`, `StubBiometricAuthenticator`) by simply passing a different witness.

### `Sendable`

`Sendable` is a marker protocol promising "safe to cross actor boundaries". Domain entities are tagged `Sendable` because use cases run on a background actor while ViewModels are `@MainActor`. The compiler refuses cross-actor passes of non-Sendable types in Swift 6 strict mode.

## In FinVault

### Repositories typed as existentials

```swift
struct SubmitTransferUseCase: SubmitTransferUseCasing {
    let accountsRepository: any AccountsRepositorying
    let transactionsRepository: any TransactionsRepositorying
    let auditLog: any AuditLogRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let appAttestService: any AppAttestServicing
    …
}
```

Five existential-typed dependencies, all injected through `AppContainer` ([`SubmitTransferUseCase.swift:21-27`](../../FinVault/FinVault/Domain/UseCases/SubmitTransferUseCase.swift#L21-L27)). The use case itself is a `struct` because it has no identity — it is a stateless function pretending to be a noun.

### Generics used only where the type really varies

Generics appear in [`FinCard<Content: View>`](../../FinVault/FinVault/DesignSystem/FinComponents.swift#L68-L82) (a wrapper over arbitrary view content) and a handful of result types. The Domain layer is fully concrete — no `Repository<T>` boilerplate. This keeps tracebacks readable and avoids generic specialization explosions.

### `Sendable` on `Money`

```swift
struct Money: Hashable, Codable, Sendable {
    let amount: Decimal
    let currencyCode: String
    …
}
```

`Money` is the most-passed value in the codebase. Marking it `Sendable` allows `SubmitTransferUseCase` (running off the main actor) to hand a `Money` to `SecureStoreActor` (an isolated actor) without a compiler diagnostic. The `let` fields make it implicitly Sendable; the explicit conformance is documentation.

### `precondition` for invariants the type enforces

```swift
static func + (lhs: Money, rhs: Money) -> Money {
    precondition(lhs.currencyCode == rhs.currencyCode, "Cannot add mixed currencies")
    return Money(amount: lhs.amount + rhs.amount, currencyCode: lhs.currencyCode)
}
```

Mixed-currency arithmetic is undefined in this app, so a debug-time crash is the right answer. **However**, `precondition` keeps firing in release builds — see ROADMAP P0 #6: this should map to a typed `VaultError` instead, and arithmetic should return `Result` or `throws` so the UI can present a clean message.

### Why no `Result<T, E>` flowing through use cases

Use cases return `async throws -> T` (see [`SubmitTransferUseCase.execute`](../../FinVault/FinVault/Domain/UseCases/SubmitTransferUseCase.swift#L49)). The Swift Concurrency story makes `throws` the ergonomic shape: `try await` composes naturally, and the typed-error tree (`VaultError`) is statically exhaustive at the catch site. `Result` is a workaround for callback-era APIs that have no place in async code.

## Best practices observed in this codebase

- Default to `struct` for any new domain or DTO type. Reach for `class` only when identity is required.
- Type all repository / service dependencies as `any P`. Type view content as `some View`.
- Mark every cross-boundary value `Sendable` from day one — adding it later cascades through compiler errors.
- Keep generics where the type genuinely varies (`FinCard<Content>`, collections). Do not generify what is concretely a single type.
- Prefer `throws` + `VaultError` over `Result`. Tests use `do { … } catch let e as VaultError`.

## Pitfalls to avoid

- **Hidden retain cycles in coordinators.** ViewModels capture coordinator closures; a strong reference back to the VM through the closure becomes a cycle. Closure captures should be `[weak self]` when the closure outlives the call.
- **`any P` in hot paths.** A `Sequence<any P>` iterating millions of elements pays witness-table cost per call. Not relevant in UI-scale code, but worth knowing.
- **Implicit `Sendable` on a class.** Reference types are not `Sendable` by default. `final class @unchecked Sendable` is a footgun unless you can prove the contained state is access-controlled (e.g. by an actor or a lock).
- **Mixing `precondition` and recoverable errors.** A `precondition` is a programmer-bug signal, not a user-facing error path. `Money` arithmetic is currently mis-classified — see ROADMAP.

## TODO

- ROADMAP P0 #6 — replace `Money` `precondition` with `MoneyArithmetic` typed error, surface in UI.
- Audit `any` vs `some` use sites once Domain stabilizes; reduce existential boxing where the concrete type is known.

## See also

- [02-error-handling.md](./02-error-handling.md) — `VaultError` tree.
- [03-Concurrency/02-mainactor-actors.md](../03-Concurrency/02-mainactor-actors.md) — actor isolation, `Sendable`.
- [01-Architecture/03-dependency-injection.md](../01-Architecture/03-dependency-injection.md) — `AppContainer` factories.
