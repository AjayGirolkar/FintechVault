---
status: living
last-updated: 2026-05-01
covers: 90c68dc
---

# Domain entities

> **TL;DR** — `Domain/Entities/` is 13 files holding ~40 entity types — the vocabulary the rest of the app speaks. Every entity is a `struct` with `let` fields conforming to `Sendable` (and usually `Hashable`, often now `Codable`/`Identifiable`). They have no behavior beyond computed convenience (`SIP.isActive`, `FinancialGoal.progressFraction`). Money lives in `Shared/Money.swift` and is the only entity used by every other one. A notable Session 7 change is that many top-level entities are now `Codable` because the new `Live*Repository` layer decodes backend JSON directly into Domain values.

## Concept

A Domain entity is a value with identity (`Identifiable`) or by-equality (`Hashable`). It encodes "what the system reasons about" — not "how it is stored" or "how it is shown". The Domain layer never references `URLSession`, `KeychainService`, or `SwiftUI.View`; it imports nothing but `Foundation`.

Entities differ from DTOs (Data Transfer Objects):

- **DTO** — shape of bytes on the wire. Lives in `Data/`.
- **Entity** — shape of meaning in the app. Lives in `Domain/`.

A repository's job is to translate one into the other so the rest of the app sees only entities.

## Why it matters

- **Pure-Foundation Domain** is portable: same types compile in a Vapor server, a CLI, a watchOS extension, an SPM package.
- **`Sendable` everywhere** lets entities cross actor boundaries (`@MainActor` ViewModel ↔ `actor SecureStoreActor`) without compiler complaints.
- **Immutability + value semantics** means a `Transaction` passed to two consumers cannot be mutated by either. The only way to "change" one is to construct a new value, making intent visible at call sites.
- **Composition over inheritance** is enforced by structs — you cannot subclass them. Variation goes through enums (`Account.Kind`, `AuditEvent.Outcome`) or protocols where appropriate.

## In FinVault

### File-by-file inventory

| File | Types defined |
|---|---|
| [`Account.swift`](../../FinVault/FinVault/Domain/Entities/Account.swift) | `Account`, `Account.Kind` |
| [`AccountsEntities.swift`](../../FinVault/FinVault/Domain/Entities/AccountsEntities.swift) | `CreditCard`, `CardDetail`, `Statement`, `AutopayMandate`, `AccountsOverview`, `NewMandateRequest` |
| [`AppNotification.swift`](../../FinVault/FinVault/Domain/Entities/AppNotification.swift) | `AppNotification`, `AppNotification.DeepLink` |
| [`AuditEvent.swift`](../../FinVault/FinVault/Domain/Entities/AuditEvent.swift) | `AuditEvent`, `AuditEvent.Kind` (32 cases), `AuditEvent.Outcome` |
| [`BalancePoint.swift`](../../FinVault/FinVault/Domain/Entities/BalancePoint.swift) | `BalancePoint` |
| [`Beneficiary.swift`](../../FinVault/FinVault/Domain/Entities/Beneficiary.swift) | `Beneficiary` |
| [`HomeSnapshot.swift`](../../FinVault/FinVault/Domain/Entities/HomeSnapshot.swift) | `HomeSnapshot` |
| [`Offer.swift`](../../FinVault/FinVault/Domain/Entities/Offer.swift) | `Offer`, `Offer.DeepLink` |
| [`PaymentsEntities.swift`](../../FinVault/FinVault/Domain/Entities/PaymentsEntities.swift) | `UPIPrefill`, `PaymentIntent`, `PaymentReceipt`, `Biller`, `BillFetchResult`, `MobileOperator`, `RechargePlan`, `TrainStation`, `TrainSearchQuery`, `TrainClass`, `TrainOption`, `TrainPassenger`, `Airport`, `FlightSearchQuery`, `FlightOption`, `FlightPassenger`, `TravelBooking` |
| [`ProfileEntities.swift`](../../FinVault/FinVault/Domain/Entities/ProfileEntities.swift) | `UserProfile`, `MaskedIdentifier`, `Address`, `KYCStatus`, `AppTheme`, `LockTimer`, `NotificationPreferences`, `PaymentPreferences`, `SupportTicket`, `SensitiveField` |
| [`SavedBill.swift`](../../FinVault/FinVault/Domain/Entities/SavedBill.swift) | `SavedBill` |
| [`Transaction.swift`](../../FinVault/FinVault/Domain/Entities/Transaction.swift) | `Transaction`, `Transaction.Direction` |
| [`WealthEntities.swift`](../../FinVault/FinVault/Domain/Entities/WealthEntities.swift) | `AssetClass`, `AssetClassSummary`, `Holding`, `PricePoint`, `SIP`, `SIP.Status`, `FinancialGoal`, `PortfolioSnapshot`, `HoldingDetail` |
| [`Shared/Money.swift`](../../FinVault/FinVault/Shared/Money.swift) | `Money` (root currency type, used by every other entity) |

### Anatomy of a typical entity

```swift
struct Transaction: Identifiable, Hashable, Codable, Sendable {
    enum Direction: String, Codable, Sendable {
        case credit
        case debit
    }

    let id: UUID
    let accountID: UUID
    let date: Date
    let merchant: String
    let memo: String?
    let amount: Money
    let direction: Direction
}
```

(See [Transaction.swift](../../FinVault/FinVault/Domain/Entities/Transaction.swift).) Six conformances/properties to notice:

- **`Identifiable`** — entities reference each other by `UUID`, not by reference. A `Transaction.accountID` is foreign-key style.
- **`Hashable`** — works as `Set` member, `ForEach(_, id: \.self)` selector, dictionary key.
- **`Sendable`** — no reference fields, all `let`. Compiler proves thread safety.
- **All `let`** — no mutation. To "edit", construct a new one.
- **Nested `enum`** for closed type variation, not separate top-level types.
- **No methods.** Behavior lives in use cases.

### The hub: `Money`

```swift
struct Money: Hashable, Codable, Sendable {
    let amount: Decimal
    let currencyCode: String
}
```

(See [`Shared/Money.swift`](../../FinVault/FinVault/Shared/Money.swift). Already documented in [02-Swift-Language/01-swift-essentials.md](../02-Swift-Language/01-swift-essentials.md).) Used by every monetary field across all entities. Provides operators (`+`, `-`, `>`), `formatted()` for display, and `precondition`-guarded mixed-currency arithmetic — the latter is ROADMAP P0 #6.

### Composition example: `HomeSnapshot`

```swift
struct HomeSnapshot: Sendable, Equatable {
    let greeting: String
    let avatarInitials: String
    let unreadNotifications: Int

    let netWorth: Money
    let netWorthDelta: Money
    let netWorthDeltaPercent: Double
    let netWorthTrend: [BalancePoint]

    let accounts: [Account]
    let upcomingBills: [SavedBill]
    let recentPayees: [Beneficiary]
    let offers: [Offer]
}
```

(See [HomeSnapshot.swift](../../FinVault/FinVault/Domain/Entities/HomeSnapshot.swift).) A composed value: built by `LoadHomeSnapshotUseCase` from five repositories, handed to `HomeTabViewModel` as a single immutable read. The ViewModel cannot accidentally hand a half-built one to the View.

### Computed convenience without behavior leaking

Some entities expose pure-derivation properties:

```swift
struct FinancialGoal: Identifiable, Hashable, Sendable {
    // …
    var progressFraction: Double {
        guard targetAmount.amount > 0 else { return 0 }
        return min(1.0, NSDecimalNumber(decimal: currentAmount.amount).doubleValue /
                   NSDecimalNumber(decimal: targetAmount.amount).doubleValue)
    }
    var isOverdue: Bool { targetDate < Date() }
}
```

Pure functions over the entity's own state — no I/O, no dependencies. Acceptable in Domain.

### Closed-set variation via enums with associated values

```swift
enum Kind: Hashable, Sendable {
    case upi(UPIPrefill)
    case bankTransfer
    case collectRequest(fromVPA: String, amount: Money)
}
```

(`PaymentIntent.Kind`, see [PaymentsEntities.swift:14-19](../../FinVault/FinVault/Domain/Entities/PaymentsEntities.swift#L14-L19).) Each variant carries the data it needs. The compiler enforces exhaustive `switch`. New payment types add a `case`, not a subclass.

`TravelBooking.Kind` follows the same pattern with even richer associated values:

```swift
enum Kind: Hashable, Sendable {
    case train(TrainOption, classCode: TrainClass.Code, passengers: [TrainPassenger], pnr: String)
    case flight(FlightOption, passengers: [FlightPassenger], bookingRef: String)
}
```

### The `var` exceptions

Most entities are fully immutable, but a small set hold `var`:

| Entity | `var` fields | Why |
|---|---|---|
| [`UserProfile`](../../FinVault/FinVault/Domain/Entities/ProfileEntities.swift#L3-L14) | `fullName`, `displayName`, `email`, `phone`, … | Profile editing screen mutates a working copy locally before save. |
| [`Address`](../../FinVault/FinVault/Domain/Entities/ProfileEntities.swift#L37-L46) | `label`, `line1`, `city`, … | Same — edit-then-save UX. |
| [`FinancialGoal`](../../FinVault/FinVault/Domain/Entities/WealthEntities.swift#L87-L104) | `name`, `targetAmount`, `currentAmount`, … | Form-driven create/edit. |
| [`TrainPassenger`](../../FinVault/FinVault/Domain/Entities/PaymentsEntities.swift#L191-L210), [`FlightPassenger`](../../FinVault/FinVault/Domain/Entities/PaymentsEntities.swift#L261-L265) | `name`, `age`, … | Passenger entry form lets the user mutate fields before booking. |
| [`SIP`](../../FinVault/FinVault/Domain/Entities/WealthEntities.swift#L59-L85) | `status` only | Pause/resume/cancel mutates state. |

The pattern is "form types": value types whose lifetime is one screen flow. Once the user submits, the use case turns the working copy into a `let`-only persisted record. The mix is ergonomic but means `Sendable` correctness depends on the `var` fields being themselves `Sendable` — they all are today, but reviewers should watch for someone adding a non-Sendable `var` (e.g. a class).

### `AuditEvent.Kind` — 32 cases, one source of truth

```swift
enum Kind: String, Codable, Sendable {
    case appLaunch
    case attestationSucceeded
    case attestationDegraded
    case biometricUnlockSucceeded
    case biometricUnlockFailed
    // … 27 more …
}
```

(See [AuditEvent.swift:4-38](../../FinVault/FinVault/Domain/Entities/AuditEvent.swift#L4-L38).) Every business action that should leave a trail gets a `.case`. Use cases reach for these by name when calling `auditLog.append(.init(kind: .transferSucceeded, …))`.

The `String`-raw conformance lets the kind survive a JSON round-trip (or future server upload). `Sendable` lets the actor-isolated audit-log append it without copying.

### Cross-cutting conformances

| Conformance | Where it appears | Why |
|---|---|---|
| `Sendable` | every entity | mandatory for crossing actor boundaries |
| `Hashable` | almost every entity | dictionary keys, `Set`, `ForEach` selectors |
| `Identifiable` | most entities with a `UUID` | SwiftUI `List`/`ForEach` integration |
| `Codable` | now many top-level entities plus nested enums and support types | enables JSON fixtures and direct live API decode |
| `Equatable` | snapshot wrappers (`HomeSnapshot`, `AccountsOverview`, `PortfolioSnapshot`) | lets ViewModels diff state for re-render decisions |

`Codable` is still not universal, but it is now much broader than in the original Session 4 snapshot. `Account`, `Transaction`, `UserProfile`, `Beneficiary`, `AppNotification`, `Offer`, `SavedBill`, large parts of `WealthEntities`, and several account/profile support types are all JSON-decodable today.

That unlocked the new live repository layer quickly, but it also changed the architectural tradeoff: the open question is no longer "should we add `Codable` later?" It is now "should we keep decoding backend payloads directly into Domain entities, or introduce DTOs to restore a stronger separation?" That tradeoff is tracked in ROADMAP P1 #81.

## Best practices observed

- **`let`-everything by default**, `var` only when a screen owns the working copy.
- **Nested enums** for closed-set variation (`Kind`, `Outcome`, `Direction`).
- **`UUID` foreign keys** between entities — never reference holding.
- **Pure-derivation computed properties** stay in Domain; anything with I/O moves to a use case.
- **`Sendable` everywhere** including nested enums — keeps the Domain happily crossable across actors.

## Pitfalls

- **`var` in entity types is contagious.** A new contributor sees `UserProfile.var fullName` and assumes the convention; before long every entity is mutable. Convention is "form types only".
- **Broad `Codable` use couples Domain to the wire.** It made the live API slice fast to build, but backend schema churn now reaches closer to `Domain/` than before.
- **`MaskedIdentifier` holds `plaintext` next to `masked`.** Convenient, but it means an entire `UserProfile` carries cleartext PAN/Aadhaar in memory. Sensitive screens should reach for the masked field by default; only the `RevealSensitiveFieldUseCase` (biometric-gated) should ever pull `plaintext`. ROADMAP-worthy: add a property-wrapper redaction story.
- **`Money.amount: Decimal` mixed-currency `precondition`** is the most dangerous behavior in Domain — see [02-Swift-Language/01-swift-essentials.md](../02-Swift-Language/01-swift-essentials.md). P0 #6.

## TODO

- ROADMAP P2 — codify "form types" exception in a doc-only convention so reviewers can call out unjustified `var` additions.
- ROADMAP P2 — `MaskedIdentifier.plaintext` access redaction strategy (e.g. property wrapper, dedicated read function with audit log).
- ROADMAP P1 #81 — decide whether Domain continues to be the live API decode target or whether DTOs/mappers should take over.
- See ROADMAP P0 #6 — `Money` mixed-currency throwing arithmetic.

## Change log

- 2026-05-01 — Updated for widespread `Codable` adoption driven by the live API repository layer.

## See also

- [02-Swift-Language/01-swift-essentials.md](../02-Swift-Language/01-swift-essentials.md) — value vs reference, `Sendable`, Money deep dive.
- [02-repository-protocols.md](./02-repository-protocols.md) — protocols whose return types are these entities.
- [03-use-cases.md](./03-use-cases.md) — orchestration over entities.
- [06-Data-Layer/02-secure-store-actor.md](../06-Data-Layer/02-secure-store-actor.md) — the actor that holds entities at rest.
