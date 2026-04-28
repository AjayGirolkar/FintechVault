---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Fixtures and `DemoSeed`

> **TL;DR** — `Data/Fixtures/` contains a single file, `DemoSeed.swift`, that builds the account-graph payload (`SecureStoreSeed`) for `SecureStoreActor`. Three accounts with stable hardcoded UUIDs, 30-day sine-wobbled balance time-series, and randomized merchant-pattern transactions. Other Mock repositories ship their own static `seed()` methods inline rather than centralising in `Fixtures/`. There is no JSON fixture infrastructure today — every fixture is Swift code. UI tests rely on the deterministic UUIDs to identify the seeded accounts.

## Concept

Fixtures are first-launch state: the data the app shows when it has nothing real to fetch yet. Two modes:

- **Demo mode** — fixtures *are* the canonical state. The app behaves as if it were a real app whose owner happens to have these accounts.
- **Test mode** — fixtures form a known starting point; tests then mutate and assert.

A good fixture is **deterministic** (same launch, same data), **realistic enough** (UI works under real-shape values, not placeholder lorem ipsum), and **named for stable identity** (UUIDs pinned literally so tests can find specific records).

## Why it matters

- **Screenshots.** Marketing/App Store screenshots are taken against the demo seed. Variance per launch breaks them.
- **UI test reliability.** A test that taps "Brokerage" only works if "Brokerage" exists with a known UUID across runs.
- **Dev velocity.** A new contributor running the app sees a populated home screen on first launch — every flow is reachable without setup.
- **Performance baseline.** A fixed N=20-transaction list lets you snapshot performance without seeding noise.

## In FinVault

### Single file: `DemoSeed.swift`

```swift
enum DemoSeed {
    static let checkingID   = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
    static let savingsID    = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
    static let investmentID = UUID(uuidString: "33333333-3333-3333-3333-333333333333")!

    static func make() -> SecureStoreSeed { … }
}
```

(See [DemoSeed.swift](../../FinVault/FinVault/Data/Fixtures/DemoSeed.swift).) An `enum` with no cases — used as a namespace. `make()` builds and returns one `SecureStoreSeed`.

### Three pinned accounts

```swift
Account(id: checkingID,   kind: .checking,   displayName: "Everyday Checking",  accountNumberSuffix: "4821", balance: Money(amount: 6_482.19))
Account(id: savingsID,    kind: .savings,    displayName: "High-Yield Savings", accountNumberSuffix: "9173", balance: Money(amount: 24_150.00))
Account(id: investmentID, kind: .investment, displayName: "Brokerage",          accountNumberSuffix: "5512", balance: Money(amount: 92_305.44))
```

(See [DemoSeed.swift:9-28](../../FinVault/FinVault/Data/Fixtures/DemoSeed.swift#L9-L28).) Three `Account.Kind` cases, three currency-defaulted `Money` values. The currency on these is whatever `Money.init(amount:)` defaults to (USD per [`Money.swift`](../../FinVault/FinVault/Shared/Money.swift)). The `MockPaymentsRepository` ships ₹-amounts on receipts — different currency. The mismatch is acceptable in demo mode; a real flow that combined them would hit `Money`'s mixed-currency `precondition`. ROADMAP P0 #6.

### Balance time-series — sine-wobbled drift

```swift
func series(start: Double, drift: Double, wobble: Double) -> [BalancePoint] {
    (0..<30).map { offset in
        let date = calendar.date(byAdding: .day, value: -29 + offset, to: today) ?? today
        let progress = Double(offset) / 29.0
        let sine = sin(progress * .pi * 2.5) * wobble
        let value = start + drift * progress + sine
        return BalancePoint(date: date, balance: Money(amount: Decimal(value)))
    }
}

let history: [UUID: [BalancePoint]] = [
    checkingID:   series(start: 5_900,  drift: 600,   wobble: 180),
    savingsID:    series(start: 23_100, drift: 1_100, wobble: 250),
    investmentID: series(start: 88_000, drift: 4_600, wobble: 1_800)
]
```

(See [DemoSeed.swift:33-47](../../FinVault/FinVault/Data/Fixtures/DemoSeed.swift#L33-L47).) Three signal layers per account:

| Component | Effect |
|---|---|
| `start` | day-0 balance |
| `drift * progress` | linear growth over 30 days (savings rate, brokerage upside) |
| `sin(progress * π * 2.5) * wobble` | 2.5-cycle sine oscillation (deposits/withdrawals/market noise) |

Sum is the balance for that day. The result is a chart that looks "alive" without being unstable across launches — the sine is deterministic over `progress`.

Note: `Date()` *is* per-launch (`today` shifts daily) but the within-series shape is constant. UI tests run in a single launch so the shape is fixed for any one run.

### Transactions — semi-deterministic

```swift
func txns(for accountID: UUID, debits: Int, credits: Int) -> [Transaction] {
    var items: [Transaction] = []
    for offset in 0..<debits {
        let spec = merchants[offset % merchants.count]
        let date = calendar.date(byAdding: .day, value: -offset, to: today) ?? today
        let amount = Decimal(Double.random(in: 8...240))
        items.append(Transaction(
            id: UUID(), accountID: accountID, date: date,
            merchant: spec.0, memo: spec.1,
            amount: Money(amount: amount), direction: .debit
        ))
    }
    // … credits …
    return items.sorted { $0.date > $1.date }
}
```

(See [DemoSeed.swift:64-85](../../FinVault/FinVault/Data/Fixtures/DemoSeed.swift#L64-L85).) Two non-determinism sources:

1. **`UUID()`** — every transaction gets a fresh ID per launch. Fine — no test pins a transaction by ID.
2. **`Double.random(in: 8...240)`** — debit amounts vary per launch.

This is intentional. Tests that need a specific amount inject their own fixture; tests that just want "a list with realistic spread" get one without writing fixture code.

The merchant pool is hand-curated for realism:

```swift
let merchants = [
    ("Blue Bottle Coffee", "Morning flat white"),
    ("Whole Foods", nil),
    ("Lyft", "Ride to office"),
    // …
]
```

Twelve merchants with optional memos. Cycles through `merchants[offset % merchants.count]` — same name shows up multiple times across the 18-debit checking list, like a real account. Memos appear on roughly half (some `nil`) — matches real-world patterns.

### Per-account fan-out

```swift
let transactions: [UUID: [Transaction]] = [
    checkingID:   txns(for: checkingID,   debits: 18, credits: 2),
    savingsID:    txns(for: savingsID,    debits: 3,  credits: 3),
    investmentID: txns(for: investmentID, debits: 2,  credits: 4)
]
```

(See [DemoSeed.swift:87-91](../../FinVault/FinVault/Data/Fixtures/DemoSeed.swift#L87-L91).) Volume matches account character — checking is busy, savings is quiet, investment has more credits than debits (deposits → asset purchases). The Transactions tab thus shows differentiated content per account.

### Other "fixtures" — scattered, not in `Fixtures/`

`Fixtures/` holds only `DemoSeed.swift`. Other Mock repos define inline statics:

| Mock | Inline seed location | Records |
|---|---|---|
| `MockBeneficiariesRepository.seed()` | inside the class | 6 beneficiaries, two favourites |
| `MockPaymentsRepository.seed()` | inside the actor | 6 receipts (train, bill, UPI, recharge, …) |
| `MockOffersRepository.activeOffers` | inline list | 3 offers |
| `MockUserProfileRepository.seedProfile()` | inside the class | 1 user profile (real name "Ajay Girolkar") |
| `MockUserProfileRepository.seedPaymentPreferences()` | inside the class | one set of limits |
| `MockNotificationsRepository.seed()` | static | seed for `NotificationsStore` |
| `MockBillersRepository`, `MockSIPsRepository`, `MockGoalsRepository`, `MockCardsRepository`, `MockStatementsRepository`, `MockMandatesRepository`, `MockTrainsRepository`, `MockFlightsRepository`, `MockOperatorsRepository` | inline | varies |

There is **no central registry**. The single-file `Fixtures/` directory implies more is meant to live there. Two reasonable structures:

1. **Per-feature fixture file** — `BeneficiariesFixture.swift`, `PaymentsFixture.swift`, … in `Fixtures/`. Mock repos call them.
2. **JSON fixture files** — `Fixtures/Beneficiaries.json`, decoded at startup. Adds a Codable layer; lets fixture editing happen without rebuilding.

Option 1 is the lowest-friction next step. Option 2 is correct strategically once Codable lands on entities.

### What `MockUserProfileRepository.seedProfile()` exposes

```swift
UserProfile(
    fullName: "Ajay Girolkar",
    email: "ajay@example.com",
    phone: "+91 98765 43210",
    primaryUPIID: "ajay@okhdfcbank",
    pan: MaskedIdentifier(masked: "•••••1234F", plaintext: "ABCDE1234F"),
    aadhaar: MaskedIdentifier(masked: "•••• •••• 5678", plaintext: "1234 5678 9012"),
    kycStatus: .full
)
```

(See [MockUserProfileRepository.swift:8-25](../../FinVault/FinVault/Data/Repositories/MockUserProfileRepository.swift#L8-L25).) Two notes:

1. **The plaintext fields are fake but realistic.** `ABCDE1234F` is the canonical PAN-format example. `1234 5678 9012` is a textbook Aadhaar shape. Safe for fixtures.
2. **The user's actual name appears.** Demo personalization. Not a leak — fully replaceable for App Store screenshots.

### UI test integration

`AppContainer.isUITesting` is set by `-uiTest`. UI tests:

- Pin `fakeBiometricSuccess` / `fakeBiometricFailure` to bypass real biometric prompts.
- Force `StubAppAttestService(result: .degraded(reason: "uiTest"))`.
- *Do not* re-seed; the launch arg flow doesn't call into `DemoSeed` differently. Determinism comes from `DemoSeed`'s pinned UUIDs alone.

Adding a `-resetSeed` arg to clear the secure store and force a fresh `seedIfNeeded` would help tests that mutate state and need a clean slate per scenario. Today, every UI test runs against accumulated mutations from prior tests in the same launch — process-isolation between tests is required to avoid bleed. ROADMAP-worthy.

## Best practices observed

- **Pinned UUIDs** for stable test identity (`11111111-...`, `22222222-...`).
- **Deterministic time-series math** — sine over progress, not random walk.
- **Hand-curated merchant pool** — feels real without being identifiable.
- **Volume varies per account character** — checking busy, savings quiet, investment skewed credit.
- **Closure-based seeding** through `seedIfNeeded { DemoSeed.make() }` — fixture build deferred until actor needs it.

## Pitfalls

- **Single-file `Fixtures/` directory implies more should live there**, but six other Mocks have inline seeds. Inconsistent home for fixture data.
- **Currency mix** between USD `DemoSeed` accounts and ₹ `MockPaymentsRepository` receipts. Couples to ROADMAP P0 #6.
- **Per-launch UUID for transactions** is fine for demo, but means a UI test cannot pin a specific debit. If a test needs that, it must inject its own fixture.
- **No JSON fixture infrastructure.** Every fixture edit requires a recompile.
- **`-resetSeed` launch arg missing** — UI tests sharing a launch see accumulated mutations.
- **Pinned name "Ajay Girolkar" inside fixtures** — fine for the project owner, but worth flagging to anyone forking.

## TODO

- ROADMAP P2 — move inline `Mock*.seed()` static methods into `Fixtures/<Domain>Fixture.swift` files for consistency.
- ROADMAP P2 — add a `-resetSeed` UI test launch argument that clears `SecureStoreActor` state before re-seeding.
- ROADMAP P2 — once entities gain `Codable` (or a DTO layer is added), consider migrating fixtures to JSON files in `Fixtures/`.
- Replace pinned `"Ajay Girolkar"` profile fixture with a generic placeholder before any external demo or App Store submission.

## See also

- [02-secure-store-actor.md](./02-secure-store-actor.md) — consumer of `DemoSeed.make()`.
- [01-mock-repositories.md](./01-mock-repositories.md) — Mock impl strategies and other inline seeds.
- [05-Domain-Layer/01-entities.md](../05-Domain-Layer/01-entities.md) — entity shapes the fixtures populate.
- ROADMAP — fixture infrastructure and `-resetSeed`.
