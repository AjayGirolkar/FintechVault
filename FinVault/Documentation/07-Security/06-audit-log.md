---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Audit Log

> **TL;DR** — `AuditEvent` is a `Sendable` struct with 32 `Kind` cases covering every sensitive operation (transfers, biometric unlock, PAN reveal, key rotation, etc.) and three `Outcome` values. `AuditLogRepositorying` exposes `append` + `recent(limit:)`. `MockAuditLogRepository` delegates to `SecureStoreActor`, which holds the log in memory capped at 200 events. Three gaps: (1) the log is in-memory only — killed app loses all history; (2) `event.detail` is a plaintext `String?` — PII like UPI IDs or amounts may be logged unencrypted; (3) no export or server-upload path exists.

## Concept

An audit log answers "who did what, when, and did it succeed?" for security-sensitive operations. In regulated fintech contexts it is a compliance artefact: regulators can demand proof that sensitive data access was gated and logged. Even without a regulatory requirement, an audit trail is essential for incident investigation.

## In FinVault

### `AuditEvent` schema

```swift
struct AuditEvent: Identifiable, Hashable, Sendable {
    let id: UUID
    let timestamp: Date
    let kind: Kind
    let outcome: Outcome
    let detail: String?
}
```

(See [AuditEvent.swift](../../FinVault/FinVault/Domain/Entities/AuditEvent.swift).) `detail` is a free-form string — call sites append contextual notes (UPI ID, transfer amount, error description). No structured schema, no field-level encryption.

### `Kind` — 32 cases

```swift
enum Kind: String, Codable, Sendable {
    case appLaunch, attestationSucceeded, attestationDegraded
    case biometricUnlockSucceeded, biometricUnlockFailed, biometricLockout
    case keyRotated
    case transferSubmitted, transferSucceeded, transferFailed
    case logout
    case wealthAccountLinked, sipPaused, sipResumed, sipCancelled, goalDeleted
    case cardPANRevealed, autopayCreated, autopayRevoked
    case qrScanned, upiPayment, collectRequest, billPayment, rechargePurchase, travelBooking
    case beneficiaryAdd, beneficiaryRemoved
    case aadhaarRevealed, profileEdited, addressEdited, paymentLimitsChanged
    case dataExportRequested, accountDeletionRequested
}
```

(See [AuditEvent.swift:4-38](../../FinVault/FinVault/Domain/Entities/AuditEvent.swift#L4-L38).) Coverage includes every sensitive operation:

| Category | Cases |
|---|---|
| App lifecycle | `appLaunch`, `logout` |
| Attestation | `attestationSucceeded`, `attestationDegraded` |
| Biometric | `biometricUnlockSucceeded`, `biometricUnlockFailed`, `biometricLockout` |
| Key management | `keyRotated` |
| Transfers | `transferSubmitted`, `transferSucceeded`, `transferFailed` |
| Payments | `upiPayment`, `billPayment`, `rechargePurchase`, `collectRequest` |
| Sensitive read | `cardPANRevealed`, `aadhaarRevealed` |
| Wealth/SIP/Goals | `wealthAccountLinked`, `sipPaused`, `sipResumed`, `sipCancelled`, `goalDeleted` |
| Profile | `profileEdited`, `addressEdited`, `paymentLimitsChanged` |
| Misc | `qrScanned`, `beneficiaryAdd`, `beneficiaryRemoved`, `autopayCreated`, `autopayRevoked`, `travelBooking`, `dataExportRequested`, `accountDeletionRequested` |

`Kind` is `Codable` — events can be serialized to JSON once a persistence layer exists.

### `Outcome`

```swift
enum Outcome: String, Codable, Sendable {
    case success
    case failure
    case info
}
```

`info` for neutral events (`appLaunch`, `qrScanned`). `success`/`failure` for gated operations. Enables filtering "show me all failed biometric attempts" without parsing `detail`.

### Repository protocol

```swift
protocol AuditLogRepositorying: Sendable {
    func append(_ event: AuditEvent) async throws
    func recent(limit: Int) async throws -> [AuditEvent]
}
```

(See [AuditLogRepository.swift](../../FinVault/FinVault/Domain/Repositories/AuditLogRepository.swift).) Two methods only. No pagination (gap — same as other repos, ROADMAP P1 #44). No delete, no search, no export.

### Mock implementation

```swift
struct MockAuditLogRepository: AuditLogRepositorying {
    let store: SecureStoreActor

    func append(_ event: AuditEvent) async throws {
        await store.appendAudit(event)
    }
    func recent(limit: Int) async throws -> [AuditEvent] {
        await store.recentAudit(limit: limit)
    }
}
```

(See [MockAuditLogRepository.swift](../../FinVault/FinVault/Data/Repositories/MockAuditLogRepository.swift).) Pattern A — struct delegating to `SecureStoreActor`. No local state; actor provides isolation and eviction.

### Storage in `SecureStoreActor`

```swift
func appendAudit(_ event: AuditEvent) {
    auditLog.insert(event, at: 0)         // newest first
    if auditLog.count > 200 {
        auditLog.removeLast(auditLog.count - 200)
    }
}
func recentAudit(limit: Int) -> [AuditEvent] {
    Array(auditLog.prefix(limit))
}
```

In-memory `[AuditEvent]`. Capped at 200 events — events beyond 200 are silently dropped (oldest first). Newest-first order via `insert(at: 0)` — O(n) per append.

### PII in `detail`

Call sites pass contextual strings such as:

- `"UPI ID: ajay@okhdfcbank, amount: ₹500"` — plaintext PII
- Error descriptions from `VaultError.localizedDescription` — may include account suffixes

`detail` is stored as `String?` in memory and would be serialized as plaintext if persisted. No field-level encryption exists. For regulatory compliance (RBI guidelines on audit trail data protection), detail fields containing account numbers, UPI IDs, or amounts should be either redacted before storage or sealed with `CryptoService`.

## Best practices observed

- **32 `Kind` cases** — comprehensive coverage from day one.
- **`Codable` on `Kind` and `Outcome`** — ready for JSON serialization once a backend exists.
- **`Sendable` throughout** — safe for actor hand-off.
- **Pattern A mock** — delegates to `SecureStoreActor`, shares isolation domain with accounts/transactions.
- **Eviction at the persistence boundary** — 200-cap enforced in `appendAudit`, not scattered across callers.

## Pitfalls

- **In-memory only.** App kill loses all audit history. Not acceptable for any real-money or compliance scenario.
- **`detail` is plaintext.** PII (UPI IDs, account suffixes, amounts) stored unencrypted. Should be sealed before persistence or redacted.
- **200-event cap with silent eviction.** No notification when old events are dropped. A regulatory audit requiring 90-day history has no path today.
- **No export or upload path.** `dataExportRequested` kind exists but no use case reads the full log and packages it. `DataExportUseCase` would need a `recent(limit: Int.max)` equivalent.
- **`insert(at: 0)` is O(n).** Fine at 200; a real persistence impl should use an append-only table.
- **No server-side copy.** If the device is wiped (lost/stolen), audit evidence is gone. Production needs server-side audit log upload.
- **`recent(limit:)` only.** No time-range filter, no kind filter at the protocol level. UI must filter client-side on the returned slice.

## TODO

- ROADMAP P0 #42 — implement persistence: append-only SQLite/SwiftData table, encrypted with `CryptoService`.
- P1 — Redact or encrypt `detail` fields containing PII before storage.
- P1 — Add `since(date:)` or pagination to `AuditLogRepositorying` for long-term history queries.
- P2 — Server-upload path: `POST /audit/events` batching recent events after each session.
- P2 — Replace `insert(at: 0)` with append + reverse-on-read once capacity grows beyond 200.

## See also

- [06-Data-Layer/02-secure-store-actor.md](../06-Data-Layer/02-secure-store-actor.md) — `appendAudit`, eviction, in-memory gap.
- [05-Domain-Layer/03-use-cases.md](../05-Domain-Layer/03-use-cases.md) — use cases that call `auditLogRepository.append`.
- [04-cryptokit.md](./04-cryptokit.md) — could seal `detail` fields before storage.
- ROADMAP P0 #42 (persistence), P1 #44 (pagination).
