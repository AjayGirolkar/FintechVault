# FinVault — Security Deep Dive (Whiteboard Pack)

Interview-ready. Each block ≤20 lines, memorizable. **Why** = sell the design. **Gotcha** = senior signal.
Source of truth: `iOSKit/Sources/SecurityKit/*` + `Documentation/07-Security/`.

---

## 1. Keychain — Biometric Access Control (ACL)

```swift
import Security

func storeBiometricGated(_ data: Data, key: String) throws {
    let acl = SecAccessControlCreateWithFlags(
        nil,
        kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly,        // accessibility axis
        [.biometryCurrentSet, .or, .devicePasscode], nil)!      // access-control axis
    let attrs: [String: Any] = [
        kSecClass as String:             kSecClassGenericPassword,
        kSecAttrService as String:       "com.finvault.keychain",
        kSecAttrAccount as String:       key,
        kSecValueData as String:         data,
        kSecAttrAccessControl as String: acl                    // NOT kSecAttrAccessible too
    ]
    SecItemDelete(attrs as CFDictionary)                        // delete-then-add, no Update
    let status = SecItemAdd(attrs as CFDictionary, nil)
    guard status == errSecSuccess else { throw KeychainError(status) }
}
```

**Why.** Two orthogonal axes. *Accessibility* (`WhenPasscodeSetThisDeviceOnly`) = when OS hands bytes: device must have a passcode, item never iCloud-migrates, wiped if passcode removed. *Access control* (`SecAccessControl`) = read-time challenge: `.biometryCurrentSet` forces Face/Touch ID, `.or .devicePasscode` gives fallback. Result: a stolen *locked* device can't read the key even if unlocked later by passcode reset.

**Gotcha.** `.biometryCurrentSet` invalidates the item the moment the enrolled biometric set changes (new finger / Face ID re-enroll) — by design, but surprises you. Set ACL **or** `kSecAttrAccessible`, never both (conflict). Reading auto-presents the LAContext prompt; you don't call LAContext yourself. `kSecUseOperationPrompt` is deprecated — use `kSecUseAuthenticationContext` with a pre-evaluated `LAContext`.

---

## 2. CryptoKit — AES-GCM Seal/Open + Key Rotation

```swift
import CryptoKit

func seal(_ plaintext: Data, key: SymmetricKey) throws -> Data {
    let box = try AES.GCM.seal(plaintext, using: key)   // fresh random nonce per call
    guard let combined = box.combined else { throw CryptoError.seal }
    return combined                                      // nonce(12) ‖ ciphertext ‖ tag(16)
}

func open(_ combined: Data, key: SymmetricKey) throws -> Data {
    let box = try AES.GCM.SealedBox(combined: combined)
    return try AES.GCM.open(box, using: key)            // throws authenticationFailure on tamper
}

func rotateKey() throws {
    let new = SymmetricKey(size: .bits256)              // Secure Enclave RNG
    let raw = new.withUnsafeBytes { Data($0) }
    // PROD ORDER: read-decrypt all w/ OLD key → re-seal w/ NEW → writeback → THEN remove old
    try keychain.set(raw, for: keyTag, protection: .biometricCurrentSet)
}
```

**Why.** GCM = authenticated encryption: ciphertext (confidentiality) + 16-byte tag (integrity). `open` rejects tampered bytes instead of returning garbage. `.combined` bundles nonce so no separate nonce store. Fresh nonce per seal → identical plaintext yields different ciphertext.

**Gotcha.** Naive rotation (remove old key first) **permanently bricks** every existing ciphertext — must re-seal before dropping the old key (FinVault's `reEncryptAll()` is still a no-op, P0 #41). Never hand-roll the nonce; CryptoKit owns it. `loadOrCreateKey` has a write side-effect → not thread-safe; serialize behind an actor. Store the key under `.biometricCurrentSet`, not `.whenPasscodeSetThisDeviceOnly`, or any unlocked process can read it (P0 #42).

---

## 3. Certificate Pinning — URLSession Delegate (SPKI)

```swift
final class PinnedSessionDelegate: NSObject, URLSessionDelegate {
    let pins: Set<Data>   // SHA256 of each pinned SPKI

    func urlSession(_ s: URLSession, didReceive ch: URLAuthenticationChallenge,
        completionHandler done: @escaping @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        guard ch.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let trust = ch.protectionSpace.serverTrust,
              SecTrustEvaluateWithError(trust, nil),                     // OS chain check FIRST
              let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate]
        else { return done(.cancelAuthenticationChallenge, nil) }

        for cert in chain {                                             // leaf → intermediate → root
            guard let pk = SecCertificateCopyKey(cert),
                  let spki = SecKeyCopyExternalRepresentation(pk, nil) as Data? else { continue }
            if pins.contains(Data(SHA256.hash(data: spki))) {
                return done(.useCredential, URLCredential(trust: trust))
            }
        }
        done(.cancelAuthenticationChallenge, nil)                       // no pin matched
    }
}
```

**Why.** Pin the **SPKI hash** (public-key info), not full cert bytes → survives cert renewal as long as the key pair is reused. `SecTrustEvaluateWithError` first so a malformed/expired/revoked chain is rejected *before* the hash check — never trust a bad chain just because a hash matches. Iterating the chain lets you pin an intermediate, cutting pin-update frequency.

**Gotcha.** **Empty pin set rejects every connection** — the classic footgun (FinVault ships `pinnedSPKIHashes: []` today, P0 #2). `URLSession` strong-refs its delegate → container owns the session or you get a retain cycle. completionHandler must be `@Sendable` for Swift 6. Only handle `ServerTrust`; other methods → `.performDefaultHandling`. No in-app pin = app-update to rotate; plan a two-pin overlap window.

---

## 4. App Attest — Device Integrity Handshake

```swift
import DeviceCheck

func prepare(serverNonce: Data) async throws -> Data {           // nonce from YOUR server
    let svc = DCAppAttestService.shared
    guard svc.isSupported else { throw AttestError.unsupported }  // false on Simulator
    let keyID = try await svc.generateKey()                       // private key born in Secure Enclave
    let hash  = Data(SHA256.hash(data: serverNonce))             // bind attestation to challenge
    let attestation = try await svc.attestKey(keyID, clientDataHash: hash)
    try keychain.set(Data(keyID.utf8), for: "attest.keyId.v1",
                     protection: .whenPasscodeSetThisDeviceOnly)  // persist keyID across launches
    return attestation                                            // → server validates w/ Apple, pins pubkey
}

func assert(request: Data, serverNonce: Data) async throws -> Data {
    let keyID = String(data: try keychain.get("attest.keyId.v1")!, encoding: .utf8)!
    let hash  = Data(SHA256.hash(data: serverNonce + request))   // challenge-bound per request
    return try await DCAppAttestService.shared.generateAssertion(keyID, clientDataHash: hash)
}
```

**Why.** `attestKey` makes Apple sign "this key was generated on a genuine, unmodified device running the real app" — server validates the receipt and pins the public key. `generateAssertion` then signs each sensitive request; server verifies the signature against that pinned key. Blocks emulators, jailbroken/repackaged builds, and raw API abuse with stolen tokens.

**Gotcha.** Challenge **must be a server-issued nonce** — a locally generated `SecRandomCopyBytes` is replayable and the server can't verify it (FinVault's current bug). Persist `keyID`: `generateKey()` is a network round-trip to Apple, don't redo it per launch. `isSupported == false` on Simulator → ship a stub for UI tests. Don't `try?`-swallow attestation on money-movement paths — fail closed or route to server risk-scoring. Half the system is server-side: assertions are worthless until a backend verifies them.

---

## 30-Second Cheat Sheet

| Layer | Primitive | One-line pitch | #1 gotcha |
|---|---|---|---|
| Keychain ACL | `SecAccessControlCreateWithFlags` | read-time biometric gate, off-device only | accessibility ≠ access-control; biometric reset nukes item |
| AES-GCM | `AES.GCM.seal/open` | authenticated encryption, nonce in `.combined` | rotate = re-seal before dropping old key |
| Pinning | `URLSessionDelegate` + SPKI SHA256 | survives cert renewal, evaluate trust first | empty pin set rejects everything |
| App Attest | `DCAppAttestService` | proves genuine device + app | challenge must be server nonce, not local |
