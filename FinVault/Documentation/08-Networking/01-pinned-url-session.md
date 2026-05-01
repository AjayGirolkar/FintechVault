---
status: living
last-updated: 2026-05-01
covers: 90c68dc
---

# Pinned URLSession

> **TL;DR** — `PinnedURLSessionDelegate` is now actively used, but indirectly: `APIClient(mode: .live)` constructs its own `CertificatePinningValidator`, wraps it in `PinnedURLSessionDelegate`, and builds a dedicated `URLSession`. The pinning story is therefore **partially wired but still incomplete**. `AppContainer` still owns a separate `certificatePinningValidator` with an empty hash set, and it does not pass those hashes into `APIClient`, so the app-level pin configuration and the live session's validator are currently disconnected.

## Concept

`URLSession` delegates authentication challenges to a `URLSessionDelegate`. When a server presents a TLS certificate, `URLSession` calls `urlSession(_:didReceive challenge:completionHandler:)`. The delegate decides: trust (pass the credential through) or cancel (abort the connection). Injecting a custom delegate is how apps enforce pinning beyond system trust stores.

## In FinVault

### Current wiring

```swift
// AppContainer.swift
lazy var certificatePinningValidator: CertificatePinningValidator = .init(pinnedSPKIHashes: [])
```

`AppContainer` still builds this validator, but it is not the one used for live requests. The actual active wiring now lives inside `APIClient.init(mode:pinnedHashes:retryPolicy:)`, where live mode constructs:

```swift
let validator = CertificatePinningValidator(pinnedSPKIHashes: pinnedHashes)
let delegate = PinnedURLSessionDelegate(validator: validator)
self.session = URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)
```

So there are now **two pinning configuration sites**:

1. `AppContainer.certificatePinningValidator` — built, empty, unused by transport.
2. `APIClient` live-mode validator — active, but also built with empty hashes unless the caller passes real pins.

### Current architecture

```
AppContainer
  ├─ certificatePinningValidator: CertificatePinningValidator   [built — empty pins, transport does not use it]
  ├─ apiClient: APIClient(mode: .mock | .live)                  [built]
  │    └─ URLSession(delegate: PinnedURLSessionDelegate)        [built in live mode]
  └─ Live*Repository(apiClient: apiClient)                      [15 repos today]
```

That means Session 5's intended delegate-based pinning architecture did land, but the ownership shifted: the pinned session is owned by `APIClient`, not by `AppContainer`.

### Intended next step

What is still missing is consolidation. The codebase should have **one source of truth** for SPKI hashes and transport construction, for example:

```swift
lazy var apiClient: APIClient = {
    APIClient(
        mode: useLiveAPI ? .live(baseURL: liveAPIBaseURL) : .mock,
        pinnedHashes: configuredSPKIHashes,
        retryPolicy: .default
    )
}()
```

### `URLSession` delegate lifecycle

`URLSession` holds a **strong reference** to its delegate until the session is invalidated. Pattern:

- **Do:** `AppContainer` owns `pinnedSession`; `pinnedSession` retains `pinnedDelegate`.
- **Don't:** let a coordinator or view model own the session — it may be deallocated mid-request.

`invalidateAndCancel()` / `finishTasksAndInvalidate()` releases the delegate reference. For an app-lifetime session, this is called on logout or app termination.

### `delegateQueue: nil`

Passing `nil` means URLSession uses its own internal serial queue for delegate callbacks. Safe for `PinnedURLSessionDelegate` because `urlSession(_:didReceive challenge:)` is synchronous in its decision path (no `await` inside). If the delegate needed async work, a custom `OperationQueue` with `maxConcurrentOperationCount = 1` would be needed.

### Challenge method filtering

```swift
guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust else {
    completionHandler(.performDefaultHandling, nil)
    return
}
```

Non-TLS challenges (HTTP Basic, client certificates, NTLM) fall through to system handling. Only server-trust challenges are intercepted. This is correct — the delegate should not break other auth schemes.

### `URLSessionConfiguration` choices

The live session now exists, and when it is built the configuration should:

- Use `.default` (disk + memory cache). Not `.ephemeral` — responses may be legitimately cached.
- Set `timeoutIntervalForRequest` (suggest 30s) and `timeoutIntervalForResource` (suggest 120s).
- Disable `httpShouldUsePipelining` if the backend is HTTP/1.1 only.
- Consider `waitsForConnectivity = true` for background scenarios.

None of these are currently customized — `APIClient` uses `.default` as-is.

### Relationship to `RetryPolicy`

`RetryPolicy` (see [02-retry-policy.md](./02-retry-policy.md)) is now consumed by `APIClient.liveRequest`. The remaining gap is policy depth: jitter, idempotency checks, and `VaultError` mapping are still missing.

## Best practices observed

- **Delegate-based pinning** — correct approach; works with `URLSession`'s async task model.
- **Dedicated session in live mode** — requests are not constructing a fresh delegate per call; the session is owned by the shared `APIClient`.
- **`Sendable` validator** — safe to capture in `@escaping @Sendable` completion handler on the delegate.

## Pitfalls

- **P0 #2 — Empty pin set.** See [07-Security/05-certificate-pinning.md](../07-Security/05-certificate-pinning.md). Must be populated before any network traffic.
- **Pinning is configured in two places.** `AppContainer` and `APIClient` both know about pinning, but only one is on the request path.
- **The active pin set is still effectively empty.** `APIClient` defaults `pinnedHashes` to `[]`, and `AppContainer` does not inject real hashes into it.
- **Transport hardening is incomplete.** `APIClient` exists, but auth headers, `VaultError` mapping, and unified request instrumentation are still missing.
- **No offline or reachability handling.** `NWPathMonitor` or `SCNetworkReachability` needed to distinguish "server error" from "device offline" for user-facing messages.
- **No request authentication.** Bearer token, API key, or signed request headers are not defined anywhere. Auth mechanism for the real backend is unspecified.

## TODO

- ROADMAP P0 #1 — finish the live-repository migration behind `-liveAPI`.
- ROADMAP P0 #2 — populate `pinnedSPKIHashes`.
- ROADMAP P1 #60 — harden `APIClient` into the production-grade network client and make it consume app-level pin configuration.

## Change log

- 2026-05-01 — Updated for `APIClient` live-mode session ownership and the new split pinning configuration.

## See also

- [07-Security/05-certificate-pinning.md](../07-Security/05-certificate-pinning.md) — validator and delegate implementation.
- [02-retry-policy.md](./02-retry-policy.md) — backoff strategy to apply in `NetworkClient`.
- [03-api-client-endpoints.md](./03-api-client-endpoints.md) — the transport layer that now owns the pinned live session.
- ROADMAP P0 #1, #2 and P1 #60.
