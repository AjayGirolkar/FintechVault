---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Pinned URLSession

> **TL;DR** — `PinnedURLSessionDelegate` is the glue between `CertificatePinningValidator` and a `URLSession`. `AppContainer` builds a `CertificatePinningValidator` (with an empty pin set — P0 #2) but **never constructs a `URLSession` from it, and no repository uses it**. All 21 repositories are mock implementations. The networking layer is scaffolded infrastructure with zero active consumers. When real repositories land, the intended architecture is `URLSession(delegate: PinnedURLSessionDelegate)` → `NetworkClient` → `Remote*Repository`.

## Concept

`URLSession` delegates authentication challenges to a `URLSessionDelegate`. When a server presents a TLS certificate, `URLSession` calls `urlSession(_:didReceive challenge:completionHandler:)`. The delegate decides: trust (pass the credential through) or cancel (abort the connection). Injecting a custom delegate is how apps enforce pinning beyond system trust stores.

## In FinVault

### Current wiring

```swift
// AppContainer.swift:31
lazy var certificatePinningValidator: CertificatePinningValidator = .init(pinnedSPKIHashes: [])
```

That is the extent of the wiring. No `PinnedURLSessionDelegate` lazy var, no `URLSession` lazy var, no `NetworkClient`. The validator is built but orphaned.

### Intended architecture (not yet implemented)

```
AppContainer
  ├─ certificatePinningValidator: CertificatePinningValidator   [built — empty pins]
  ├─ pinnedDelegate: PinnedURLSessionDelegate                   [not built]
  ├─ pinnedSession: URLSession                                  [not built]
  ├─ networkClient: NetworkClient                               [not built]
  └─ accountsRepository: any AccountsRepositorying             [currently MockAccountsRepository]
         └─ RemoteAccountsRepository(client: networkClient)    [not yet]
```

Wiring code that would need to be added to `AppContainer`:

```swift
lazy var pinnedDelegate = PinnedURLSessionDelegate(validator: certificatePinningValidator)
lazy var pinnedSession  = URLSession(configuration: .default,
                                     delegate: pinnedDelegate,
                                     delegateQueue: nil)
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

When the pinned session is built, the configuration should:

- Use `.default` (disk + memory cache). Not `.ephemeral` — responses may be legitimately cached.
- Set `timeoutIntervalForRequest` (suggest 30s) and `timeoutIntervalForResource` (suggest 120s).
- Disable `httpShouldUsePipelining` if the backend is HTTP/1.1 only.
- Consider `waitsForConnectivity = true` for background scenarios.

None of these are currently set — the session doesn't exist yet.

### Relationship to `RetryPolicy`

`RetryPolicy` (see [02-retry-policy.md](./02-retry-policy.md)) defines backoff logic but has no call site. When real repos land, the `NetworkClient` wrapping `pinnedSession` should apply `RetryPolicy.default` on transient `URLError` codes (`.timedOut`, `.networkConnectionLost`, `.notConnectedToInternet`) before surfacing a `VaultError.network`.

## Best practices observed

- **Delegate-based pinning** — correct approach; works with `URLSession`'s async task model.
- **Single shared session** — one `URLSession` per app (not one per request). Sessions are expensive objects.
- **`Sendable` validator** — safe to capture in `@escaping @Sendable` completion handler on the delegate.

## Pitfalls

- **P0 #2 — Empty pin set.** See [07-Security/05-certificate-pinning.md](../07-Security/05-certificate-pinning.md). Must be populated before any network traffic.
- **P0 #1 — Session never wired.** The entire networking stack (session → client → remote repos) doesn't exist. All 21 repos are mock.
- **No `NetworkClient` abstraction.** When repos are added, they should go through a typed `NetworkClient` (handles base URL, auth headers, JSON decode) rather than calling `URLSession` directly. No such type exists yet.
- **No offline or reachability handling.** `NWPathMonitor` or `SCNetworkReachability` needed to distinguish "server error" from "device offline" for user-facing messages.
- **No request authentication.** Bearer token, API key, or signed request headers are not defined anywhere. Auth mechanism for the real backend is unspecified.

## TODO

- ROADMAP P0 #1 — implement `RemoteAccountsRepository` (and other real repos) behind `-useRemoteRepo` launch arg.
- ROADMAP P0 #2 — populate `pinnedSPKIHashes`.
- Add `pinnedDelegate` and `pinnedSession` lazy vars to `AppContainer`.
- Design `NetworkClient` type: base URL, auth header injection, JSON decode pipeline, error mapping to `VaultError.network`.
- Apply `RetryPolicy` in `NetworkClient` for transient errors.

## See also

- [07-Security/05-certificate-pinning.md](../07-Security/05-certificate-pinning.md) — validator and delegate implementation.
- [02-retry-policy.md](./02-retry-policy.md) — backoff strategy to apply in `NetworkClient`.
- ROADMAP P0 #1, #2.
