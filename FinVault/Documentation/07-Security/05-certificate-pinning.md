---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Certificate Pinning

> **TL;DR** — `CertificatePinningValidator` checks inbound TLS certificates against a set of pinned SPKI SHA-256 hashes. `PinnedURLSessionDelegate` wires it into `URLSession` via `urlSession(_:didReceive challenge:completionHandler:)`. **P0 gap: `AppContainer` initialises the validator with an empty `pinnedSPKIHashes` set, so the delegate would reject every connection if it were ever used for real requests.** The `PinnedURLSessionDelegate` is constructed in `AppContainer` but not attached to any active `URLSession` backing a repository — all repos are mock today, so this is latent but must be fixed before any real network traffic.

## Concept

TLS certificate pinning prevents a valid-but-attacker-controlled CA from issuing a cert that your app accepts. Two pinning strategies:

- **Certificate pinning** — pin the full DER bytes. Brittle: breaks on cert renewal.
- **SPKI pinning (Subject Public Key Info)** — pin the SHA-256 hash of the public key bytes. Survives cert renewal as long as the key pair is reused. Best practice for mobile apps.

FinVault implements SPKI pinning.

## In FinVault

### `CertificatePinningValidator`

```swift
struct CertificatePinningValidator: Sendable {
    enum Decision: Sendable, Equatable { case trust; case reject(reason: String) }
    let pinnedSPKIHashes: Set<Data>

    func evaluate(trust: SecTrust) -> Decision { … }
    static func spkiSHA256(for certificate: SecCertificate) -> Data? { … }
}
```

(See [CertificatePinningValidator.swift](../../FinVault/FinVault/Data/Networking/CertificatePinningValidator.swift).) Pure value type, `Sendable`, no mutable state. Takes a `Set<Data>` of pre-computed SPKI SHA-256 hashes at init time.

### Evaluation algorithm

```swift
func evaluate(trust: SecTrust) -> Decision {
    guard SecTrustEvaluateWithError(trust, &cfError) else {
        return .reject(reason: "SecTrustEvaluateWithError failed")
    }
    let count = SecTrustGetCertificateCount(trust)
    guard count > 0 else { return .reject(reason: "Empty certificate chain") }

    for index in 0..<count {
        guard let certificate = SecTrustGetCertificateAtIndex(trust, index) else { continue }
        if let hash = Self.spkiSHA256(for: certificate), pinnedSPKIHashes.contains(hash) {
            return .trust
        }
    }
    return .reject(reason: "No pinned SPKI hash matched the chain")
}
```

(See [CertificatePinningValidator.swift:13-29](../../FinVault/FinVault/Data/Networking/CertificatePinningValidator.swift#L13-L29).) Steps:

1. `SecTrustEvaluateWithError` — OS validates the chain against system roots. Rejects expired, self-signed, or revoked certs before pinning check.
2. Iterate the chain (leaf index 0, intermediate, root) — first match wins. Pinning an intermediate or root cert allows leaf renewal without pin update.
3. `spkiSHA256` — extracts public key bytes via `SecCertificateCopyKey + SecKeyCopyExternalRepresentation`, SHA-256 hashes them.
4. `pinnedSPKIHashes.contains(hash)` — O(1) `Set` lookup.

**Empty-set footgun:** if `pinnedSPKIHashes` is empty, the loop body never matches → always `.reject`. With the current `AppContainer` wiring, this means every real HTTPS request would be cancelled.

### SPKI extraction

```swift
static func spkiSHA256(for certificate: SecCertificate) -> Data? {
    guard let publicKey = SecCertificateCopyKey(certificate) else { return nil }
    var cfError: Unmanaged<CFError>?
    guard let keyData = SecKeyCopyExternalRepresentation(publicKey, &cfError) as Data? else {
        return nil
    }
    let digest = SHA256.hash(data: keyData)
    return Data(digest)
}
```

(See [CertificatePinningValidator.swift:31-39](../../FinVault/FinVault/Data/Networking/CertificatePinningValidator.swift#L31-L39).) Uses CryptoKit `SHA256` — same import as `CryptoService`. `SecKeyCopyExternalRepresentation` returns the raw key bytes in ANSI X9.63 format for EC keys, or PKCS#1 DER for RSA.

### `PinnedURLSessionDelegate`

```swift
final class PinnedURLSessionDelegate: NSObject, URLSessionDelegate {
    private let validator: CertificatePinningValidator

    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void)
    {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let serverTrust = challenge.protectionSpace.serverTrust else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        switch validator.evaluate(trust: serverTrust) {
        case .trust:   completionHandler(.useCredential, URLCredential(trust: serverTrust))
        case .reject:  completionHandler(.cancelAuthenticationChallenge, nil)
        }
    }
}
```

(See [PinnedURLSessionDelegate.swift](../../FinVault/FinVault/Data/Networking/PinnedURLSessionDelegate.swift).) Only intercepts `NSURLAuthenticationMethodServerTrust`. Other challenge types (client cert, proxy auth) fall through to `.performDefaultHandling`. On reject: `Logger.network.error` logs the reason, then cancels the challenge — URLSession surfaces this as a `URLError.cancelled`.

### Current wiring state

`AppContainer` builds `CertificatePinningValidator(pinnedSPKIHashes: [])` and `PinnedURLSessionDelegate(validator:)`. A `URLSession(configuration:delegate:)` is presumably also constructed, but **zero repository implementations use it** — all 21 repos are mock. The delegate exists as infrastructure but is inert today.

When real repos land:

```swift
// Intended wiring (not present yet):
let session = URLSession(configuration: .default, delegate: pinnedDelegate, delegateQueue: nil)
let networkClient = NetworkClient(session: session)
let accountsRepo = RemoteAccountsRepository(client: networkClient)
```

### No tests for networking layer

`FinVaultTests/` has no test file for `CertificatePinningValidator` or `PinnedURLSessionDelegate`. Minimum needed:

- `evaluate` returns `.trust` for a cert whose SPKI hash is in the pinned set.
- `evaluate` returns `.reject` for a cert whose hash is not pinned.
- `evaluate` returns `.reject` when `pinnedSPKIHashes` is empty (the current production state).
- `evaluate` returns `.reject` for an expired chain (depends on real `SecTrust` construction — may require test certs).

These can be tested by constructing `SecCertificate` from test DER bytes without network I/O.

## Best practices observed

- **SPKI pinning** — survives cert renewal; more maintainable than full-cert pinning.
- **`SecTrustEvaluateWithError` first** — OS chain validation before pin check; don't trust a malformed chain even if a hash matches.
- **Iterate the full chain** — allows pinning an intermediate, reducing pin-update frequency.
- **`Sendable` validator** — safe to share across async contexts.
- **`completionHandler` typed `@Sendable`** — Swift 6 concurrency-safe delegate pattern.

## Pitfalls

- **P0 — Empty pin set in `AppContainer`.** `CertificatePinningValidator(pinnedSPKIHashes: [])` rejects every connection. Pin the real backend leaf + intermediate SPKI hashes before any real network traffic.
- **No `URLSession` wired to repos.** The delegate is built but unused — the gap will surface at the moment the first real repo is added, not before.
- **No tests.** Pin validation logic is untested. A regression (e.g., accidentally passing an empty set) would be silent.
- **`SecKeyCopyExternalRepresentation` returns `nil` for some key types.** Elliptic Curve keys on some older hardware may fail. The `guard` returns `nil`, which causes the certificate to be skipped (not rejected) — a conservative skip is correct behavior here.
- **Pin rotation requires an app update** (or a `pinnedSPKIHashes` value delivered via remote config). No kill-switch for emergency pin bypass exists (ROADMAP P0 #4).
- **`final class` delegate** — `URLSession` holds a strong reference to its delegate. Ensure the `AppContainer` owns the session, not the other way around, to avoid retain cycles.

## TODO

- ROADMAP P0 #2 — populate `pinnedSPKIHashes` with real backend SPKI hashes (leaf + intermediate) before production.
- Add unit tests: trust/reject/empty-set cases using constructed `SecCertificate` test fixtures.
- Wire `PinnedURLSessionDelegate` to the `URLSession` that will back real repository implementations (ROADMAP P0 #1).
- Design pin rotation strategy: new pin delivered in advance, two-pin window during transition.
- Consider `NSPinnedDomains` in `Info.plist` as a supplementary layer for OS-level pinning.

## See also

- [08-Networking/01-pinned-url-session.md](../08-Networking/01-pinned-url-session.md) — `URLSession` composition with this delegate.
- ROADMAP P0 #1 (replace mock repos), #2 (empty pin set), #4 (kill-switch).
