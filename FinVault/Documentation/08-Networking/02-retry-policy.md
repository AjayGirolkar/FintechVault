---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Retry Policy

> **TL;DR** — `RetryPolicy` is a 14-line `Sendable` value type that computes exponential-backoff delays: `baseDelay × 2^(attempt-1)`, capped at `maxDelay`. `RetryPolicy.default` is `maxAttempts: 3, baseDelay: 0.3s, maxDelay: 5.0s`. **No call site exists** — no `URLSession` task, no repository, no use case uses it. It is unused infrastructure.

## Concept

Exponential backoff retries a transient failure with increasing wait times between attempts. The wait grows geometrically (`0.3 → 0.6 → 1.2 → …`) to avoid thundering-herd effects when many clients retry simultaneously. A `maxDelay` cap prevents arbitrarily long waits.

Retry is appropriate for: network timeouts, 503 Service Unavailable, connection resets.
Retry is **not** appropriate for: 4xx client errors, authentication failures, operations that are not idempotent (POST a payment without server-side deduplication).

## In FinVault

### Implementation

```swift
struct RetryPolicy: Sendable {
    let maxAttempts: Int
    let baseDelay: TimeInterval
    let maxDelay: TimeInterval

    static let `default` = RetryPolicy(maxAttempts: 3, baseDelay: 0.3, maxDelay: 5.0)

    func delay(for attempt: Int) -> TimeInterval {
        let exponential = baseDelay * pow(2.0, Double(attempt - 1))
        return min(exponential, maxDelay)
    }
}
```

(See [RetryPolicy.swift](../../FinVault/FinVault/Data/Networking/RetryPolicy.swift).)

### Backoff schedule for `RetryPolicy.default`

| Attempt | Formula | Delay |
|---|---|---|
| 1 | 0.3 × 2⁰ | 0.30 s |
| 2 | 0.3 × 2¹ | 0.60 s |
| 3 | 0.3 × 2² | 1.20 s |
| 4+ | capped | 5.00 s |

Three attempts means the caller sees at most two waits (0.30 + 0.60 = 0.90s total) before the third attempt. If attempt 3 fails, the error propagates — no wait after the final attempt.

### No jitter

The formula is deterministic — no random jitter. For a production service under load, simultaneous retries from many clients will all wake at the same time and retry together (thundering herd). Adding jitter (`delay + Double.random(in: 0...delay * 0.3)`) breaks this synchrony. A common pattern is full-jitter: `Double.random(in: 0...min(exponential, maxDelay))`.

### Intended usage pattern (not yet wired)

```swift
func execute<T>(policy: RetryPolicy = .default, work: () async throws -> T) async throws -> T {
    var lastError: Error
    for attempt in 1...policy.maxAttempts {
        do {
            return try await work()
        } catch {
            lastError = error
            guard shouldRetry(error), attempt < policy.maxAttempts else { throw error }
            try await Task.sleep(nanoseconds: UInt64(policy.delay(for: attempt) * 1_000_000_000))
        }
    }
    throw lastError
}

private func shouldRetry(_ error: Error) -> Bool {
    guard let urlError = error as? URLError else { return false }
    switch urlError.code {
    case .timedOut, .networkConnectionLost, .notConnectedToInternet: return true
    default: return false
    }
}
```

This pattern wraps any `async throws` closure. `shouldRetry` gates retry on transient `URLError` codes only — 4xx responses (mapped to `VaultError`) are not retried.

### Idempotency concern for payments

Payment operations (`PayViaUPIUseCase`, `PayBillUseCase`) must not be retried automatically without server-side idempotency keys. Retrying a debit after a network timeout could double-charge. The retry layer in `NetworkClient` should:

1. Only retry `GET` requests and explicitly idempotent `POST` requests.
2. For payment `POST`, propagate the error immediately and let the user re-initiate.
3. Alternatively, require a server-issued `X-Idempotency-Key` per payment session, so a retry is safe.

## Best practices observed

- **`Sendable` struct** — safe to share across async contexts and actors.
- **`maxDelay` cap** — prevents unbounded waits.
- **`delay(for:)` pure function** — testable without side effects.
- **Named `default`** — ergonomic default for call sites.

## Pitfalls

- **No call site.** `RetryPolicy` is unused. All repos are mock; there is no network operation to retry.
- **No jitter.** Thundering-herd risk under load.
- **No idempotency guard.** Using `RetryPolicy.default` on payment POST calls would be unsafe.
- **`attempt` is 1-indexed** — `delay(for: 0)` returns `0.3 × 2^(-1) = 0.15s`, which is a valid but undocumented edge case. Call sites must start at `attempt = 1`.
- **No circuit breaker.** Repeated failures across many requests should trip a circuit (stop retrying until a health check passes). Not present.

## TODO

- P1 — Implement `NetworkClient` that applies `RetryPolicy` for transient errors. Wire to `PinnedURLSessionDelegate`-backed `URLSession`.
- P1 — Add jitter to `delay(for:)`.
- P1 — Add `shouldRetry(_ error: Error, method: HTTPMethod) -> Bool` gate to exclude non-idempotent payment calls.
- P2 — Implement a circuit-breaker on top of `RetryPolicy`.
- P2 — Add unit tests: delay values for attempts 1–5, cap enforcement, idempotency gate.

## See also

- [01-pinned-url-session.md](./01-pinned-url-session.md) — `URLSession` that would use this policy.
- [07-Security/05-certificate-pinning.md](../07-Security/05-certificate-pinning.md) — networking stack peer.
- ROADMAP P0 #1 (replace mock repos with real network impls).
