---
doc: 04-data-model
status: draft
owner: engineering
last-updated: 2026-04-20
---

# 04 — Data Model

> All entities in the **Domain** layer (imports only `Foundation`). All repositories are **protocols** in Domain; `Mock*` concrete implementations live in Data. Remote implementations (deferred) will follow the same protocols.

## Existing entities (unchanged)

From [REQUIREMENTS.md](../REQUIREMENTS.md) and current code — these stay as-is and are reused across tabs:

| Entity | File | Used by |
|---|---|---|
| `Account` | [Account.swift](../FinVault/FinVault/Domain/Entities/Account.swift) | Home hero, Accounts tab, Transfer flow |
| `Transaction` | [Transaction.swift](../FinVault/FinVault/Domain/Entities/Transaction.swift) | Account detail, Transactions history |
| `AuditEvent` | [AuditEvent.swift](../FinVault/FinVault/Domain/Entities/AuditEvent.swift) | Profile → Security |
| `BalancePoint` | [BalancePoint.swift](../FinVault/FinVault/Domain/Entities/BalancePoint.swift) | Charts across Home & Accounts |
| `Money` | [Money.swift](../FinVault/FinVault/Shared/Money.swift) | Everywhere |

## New entities — grouped by domain

### Identity & Profile

```swift
struct UserProfile: Identifiable, Sendable, Equatable {
    let id: UUID
    var fullName: String
    var displayName: String
    var avatarInitials: String
    var dateOfBirth: Date
    var email: String
    var phone: String
    var primaryUPIID: String            // e.g. "rohan@okhdfcbank"
    var pan: MaskedIdentifier            // stores masked form only; full value in Keychain
    var aadhaar: MaskedIdentifier
    var kycStatus: KYCStatus
    var primaryAddressID: UUID?
}

struct MaskedIdentifier: Sendable, Equatable {
    let masked: String                   // "•••••12F4A"
    // Full value retrieved lazily via KeychainService on demand
}

enum KYCStatus: String, Codable, Sendable {
    case full
    case minimum
    case pending
    case rejected
}

struct Address: Identifiable, Sendable, Equatable, Codable {
    let id: UUID
    var label: String                    // "Home", "Office"
    var line1: String
    var line2: String?
    var city: String
    var state: String
    var pincode: String
    var country: String                  // "India"
    var isPrimary: Bool
}

struct Beneficiary: Identifiable, Sendable, Equatable, Codable {
    let id: UUID
    var name: String
    var nickname: String?
    var kind: Kind
    var isFavourite: Bool
    var lastUsedAt: Date?
    enum Kind: Codable, Sendable, Equatable {
        case upi(vpa: String)
        case bank(accountNumber: String, ifsc: String)
        case contact(phone: String)
    }
}
```

### Banking

```swift
// Account already exists; extend its `kind` (optional, backward-compatible):
extension Account {
    enum Kind: String, Codable, Sendable {
        case savings, current, salary, wallet
    }
    // `kind` is optional on the existing struct for migration ease.
}

struct CreditCard: Identifiable, Sendable, Equatable {
    let id: UUID
    var issuer: String                   // "HDFC", "ICICI", "Axis"
    var network: Network                 // Visa, Mastercard, RuPay, Amex
    var nickname: String                 // "HDFC Millennia"
    var panMasked: String                // "•••• •••• •••• 4821"
    var expiry: CardExpiry               // month/year
    var creditLimit: Money
    var availableLimit: Money
    var outstandingBalance: Money
    var minAmountDue: Money
    var totalAmountDue: Money
    var dueDate: Date?
    var statementDate: Date?
    var rewardsBalance: Int              // points
    var gradientHint: GradientHint       // for CardVisual colour
    enum Network: String, Codable, Sendable { case visa, mastercard, rupay, amex, diners }
    struct CardExpiry: Codable, Sendable, Equatable { let month: Int; let year: Int }
    enum GradientHint: String, Codable, Sendable { case indigo, emerald, slate, rose, amber }
}

struct Statement: Identifiable, Sendable, Equatable {
    let id: UUID
    let accountOrCardID: UUID
    let period: DateInterval
    let totalCredits: Money
    let totalDebits: Money
    let transactionCount: Int
    let pdfAvailable: Bool               // mocked
}
```

### Payments

```swift
struct UPIAccount: Identifiable, Sendable, Equatable {
    let id: UUID
    let linkedAccountID: UUID            // → Account
    let vpa: String                      // "rohan@okhdfcbank"
    var isDefault: Bool
    var dailyLimit: Money                // user preference or system default
    var perTxnLimit: Money
}

struct PaymentIntent: Sendable, Equatable {
    let id: UUID
    let kind: Kind
    let payee: Payee
    let amount: Money
    let note: String?
    enum Kind: String, Codable, Sendable { case send, collect, bill, recharge, booking, transfer }
    struct Payee: Sendable, Equatable, Codable {
        let name: String
        let identifier: String           // VPA / account number / biller ref / phone
        let identifierKind: IdentifierKind
        enum IdentifierKind: String, Codable, Sendable {
            case upi, bankAccount, phone, biller, operatorRef, travelOrder
        }
    }
}

struct PaymentReceipt: Identifiable, Sendable, Equatable {
    let id: UUID
    let intent: PaymentIntent
    let timestamp: Date
    let status: Status
    let referenceNumber: String          // "RRN" or local ref
    let failureReason: String?
    enum Status: String, Codable, Sendable { case succeeded, failed, pending }
}

struct Biller: Identifiable, Sendable, Equatable {
    let id: UUID
    let category: Category
    let name: String                     // "BESCOM", "Mahanagar Gas"
    let region: String?                  // "Karnataka", nil for pan-India
    let consumerLabel: String            // "Consumer Number" / "RR Number"
    let amountEditable: Bool             // some billers require exact bill amount
    enum Category: String, Codable, Sendable, CaseIterable {
        case electricity, dth, gas, lpg, water, broadband, mobilePostpaid
        case insurance, loanEMI, creditCard, municipalTax, educationFee, rental, subscription
    }
}

struct SavedBill: Identifiable, Sendable, Equatable {
    let id: UUID
    let billerID: UUID
    var consumerNumber: String
    var nickname: String
    var lastPaidAmount: Money?
    var lastPaidAt: Date?
    var autopayMandateID: UUID?
    var upcomingDueDate: Date?
    var upcomingDueAmount: Money?
}

struct MobileOperator: Identifiable, Sendable, Equatable {
    let id: UUID
    let name: String                     // "Jio", "Airtel", "Vi", "BSNL"
    let kind: ConnectionKind
    enum ConnectionKind: String, Codable, Sendable { case prepaid, postpaid }
}

struct RechargePlan: Identifiable, Sendable, Equatable {
    let id: UUID
    let operatorID: UUID
    let amount: Money
    let validityDays: Int
    let benefits: [Benefit]
    let category: Category
    enum Category: String, Codable, Sendable, CaseIterable {
        case popular, dataPack, unlimited, talktime, roaming, oneTime
    }
    struct Benefit: Sendable, Equatable, Codable {
        let kind: BenefitKind
        let text: String                 // "1.5 GB/day", "Unlimited calls", "100 SMS/day"
        enum BenefitKind: String, Codable, Sendable { case data, calls, sms, ott, validity }
    }
}

struct AutopayMandate: Identifiable, Sendable, Equatable {
    let id: UUID
    let linkedBillID: UUID?
    let payeeName: String
    let maxAmount: Money
    let frequency: Frequency
    let startDate: Date
    let endDate: Date?
    var status: Status
    enum Frequency: String, Codable, Sendable { case monthly, quarterly, halfYearly, yearly, asPresented }
    enum Status: String, Codable, Sendable { case active, paused, revoked, expired }
}
```

### Wealth

```swift
enum AssetClass: String, Codable, Sendable, CaseIterable {
    case stocks, mutualFunds, nps, epf, fixedDeposits, gold, crypto, realEstate, cashAndBank, others
    var displayName: String { ... }
    var icon: String { ... }           // SF Symbol name
}

struct PortfolioSnapshot: Sendable, Equatable {
    let netWorth: Money
    let dayChange: Money
    let dayChangePercent: Double
    let allTimeReturn: Money
    let allTimeReturnPercent: Double
    let byClass: [AssetClass: AssetClassSummary]
}

struct AssetClassSummary: Sendable, Equatable {
    let assetClass: AssetClass
    let currentValue: Money
    let investedValue: Money
    let dayChange: Money
    let dayChangePercent: Double
    let holdingsCount: Int
    let sparkline: [Double]            // normalised 30-day series
}

struct Holding: Identifiable, Sendable, Equatable {
    let id: UUID
    let assetClass: AssetClass
    let name: String                     // "Reliance Industries" / "Parag Parikh Flexi Cap"
    let symbol: String                   // "RELIANCE" / scheme code
    let quantity: Double
    let avgBuyPrice: Money
    let currentPrice: Money
    let currentValue: Money
    let investedValue: Money
    let dayChange: Money
    let dayChangePercent: Double
    let totalReturn: Money
    let totalReturnPercent: Double
    let priceHistory: [PricePoint]       // 90d
}

struct PricePoint: Sendable, Equatable, Codable {
    let date: Date
    let price: Double
}

struct MutualFundScheme: Identifiable, Sendable, Equatable {
    let id: UUID
    let holdingID: UUID                  // → Holding
    let schemeName: String
    let amc: String                      // "HDFC MF"
    let category: String                 // "Flexi Cap", "Large Cap"
    let rating: Int                      // 1..5 stars
    let expenseRatio: Double
    let activeSIPs: [SIP.ID]
}

struct NPSAccount: Identifiable, Sendable, Equatable {
    let id: UUID
    let pran: String                     // masked
    let schemeMix: [SchemeAllocation]
    let currentValue: Money
    let contributions: Money
    let lastContributionAt: Date?
    let retirementAge: Int
    struct SchemeAllocation: Sendable, Equatable, Codable {
        let schemeName: String
        let percentage: Double
        let value: Money
    }
}

struct EPFAccount: Identifiable, Sendable, Equatable {
    let id: UUID
    let uan: String                      // masked
    let employer: String
    let memberSince: Date
    let currentBalance: Money
    let employeeContribution: Money
    let employerContribution: Money
    let pensionContribution: Money
    let lastContributionMonth: DateComponents
}

struct FixedDeposit: Identifiable, Sendable, Equatable {
    let id: UUID
    let bank: String
    let principal: Money
    let interestRate: Double
    let startDate: Date
    let maturityDate: Date
    let maturityAmount: Money
    let autoRenew: Bool
}

struct SIP: Identifiable, Sendable, Equatable {
    let id: UUID
    let holdingID: UUID?                 // may be nil for new SIPs
    let schemeName: String
    let amount: Money
    let frequency: Frequency
    let nextInstallmentDate: Date?
    let startedAt: Date
    let totalInstalled: Money
    var status: Status
    enum Frequency: String, Codable, Sendable { case weekly, monthly, quarterly }
    enum Status: String, Codable, Sendable { case active, paused, cancelled }
}

struct FinancialGoal: Identifiable, Sendable, Equatable {
    let id: UUID
    let name: String                     // "Retirement", "Down payment"
    let icon: String                     // SF Symbol
    let targetAmount: Money
    let targetDate: Date
    let currentAmount: Money
    let monthlyContribution: Money
    var linkedHoldingIDs: [UUID]
    var progress: Double                 // 0.0–1.0
}
```

### Travel

```swift
enum TravelKind: String, Codable, Sendable { case train, flight }

struct TrainStation: Identifiable, Sendable, Equatable, Codable {
    let id: String                       // station code (e.g. "SBC")
    let name: String
    let city: String
}

struct Airport: Identifiable, Sendable, Equatable, Codable {
    let id: String                       // IATA code
    let name: String
    let city: String
}

struct TrainSearchQuery: Sendable, Equatable {
    let from: TrainStation
    let to: TrainStation
    let date: Date
    let classPreference: TrainClass
    enum TrainClass: String, Codable, Sendable { case anyClass, sleeper, ac3, ac2, ac1, chairCar, executive }
}

struct TrainOption: Identifiable, Sendable, Equatable {
    let id: UUID
    let number: String                   // "12628"
    let name: String                     // "Karnataka Express"
    let departureTime: Date
    let arrivalTime: Date
    let duration: TimeInterval
    let availability: [ClassAvailability]
    struct ClassAvailability: Sendable, Equatable, Codable {
        let classCode: String            // "3A", "2A", "SL"
        let status: String               // "Available 14", "WL 23", "RAC 5"
        let fare: Money
    }
}

struct FlightSearchQuery: Sendable, Equatable {
    let from: Airport
    let to: Airport
    let date: Date
    let passengers: Int
    let travelClass: FlightClass
    enum FlightClass: String, Codable, Sendable { case economy, premiumEconomy, business, first }
}

struct FlightOption: Identifiable, Sendable, Equatable {
    let id: UUID
    let airline: String                  // "IndiGo"
    let flightNumber: String             // "6E 5267"
    let departureTime: Date
    let arrivalTime: Date
    let duration: TimeInterval
    let stops: Int
    let fare: Money
    let baggageAllowance: String
}

struct TravelBooking: Identifiable, Sendable, Equatable {
    let id: UUID
    let kind: TravelKind
    let reference: String                // mocked PNR or booking ref
    let passengerNames: [String]
    let fare: Money
    let status: Status
    let bookedAt: Date
    enum Status: String, Codable, Sendable { case confirmed, pending, cancelled, waitlisted }
}
```

### Meta

```swift
struct Notification: Identifiable, Sendable, Equatable {
    let id: UUID
    let kind: Kind
    let title: String
    let body: String
    let receivedAt: Date
    var isRead: Bool
    let actionableDeepLink: URL?
    enum Kind: String, Codable, Sendable { case payment, reminder, security, offer, system }
}

struct Offer: Identifiable, Sendable, Equatable {
    let id: UUID
    let title: String
    let caption: String
    let imageAssetName: String
    let deepLink: URL?
    let validUntil: Date
}

struct UserPreferences: Sendable, Equatable, Codable {
    var hideAmounts: Bool
    var largeAmountOTPThreshold: Money?
    var appLockTimerSeconds: Int         // foreground re-auth window
    var defaultUPIAccountID: UUID?
    var preferredLanguage: String        // "en" only for MVP
    var notificationPreferences: NotificationPreferences
}

struct NotificationPreferences: Sendable, Equatable, Codable {
    var payments: Bool
    var reminders: Bool
    var security: Bool
    var offers: Bool
}
```

## Repository protocols — grouped by domain

All protocols are `Sendable`, methods are `async throws`, live in `Domain/Repositories/`.

### Identity & Profile

```swift
protocol UserProfileRepositorying: Sendable {
    func fetchProfile() async throws -> UserProfile
    func updateProfile(_ profile: UserProfile) async throws -> UserProfile
}

protocol AddressesRepositorying: Sendable {
    func fetchAddresses() async throws -> [Address]
    func upsert(_ address: Address) async throws -> Address
    func delete(id: UUID) async throws
    func setPrimary(id: UUID) async throws
}

protocol BeneficiariesRepositorying: Sendable {
    func fetchAll() async throws -> [Beneficiary]
    func favourites() async throws -> [Beneficiary]
    func upsert(_ beneficiary: Beneficiary) async throws -> Beneficiary
    func delete(id: UUID) async throws
}

protocol UserPreferencesRepositorying: Sendable {
    func fetch() async throws -> UserPreferences
    func update(_ prefs: UserPreferences) async throws -> UserPreferences
}
```

### Banking (extending existing)

```swift
protocol CardsRepositorying: Sendable {
    func fetchCards() async throws -> [CreditCard]
    func card(id: UUID) async throws -> CreditCard
    func revealPAN(for id: UUID) async throws -> String   // biometric-gated upstream
}

protocol StatementsRepositorying: Sendable {
    func statements(for ownerID: UUID, kind: Kind) async throws -> [Statement]
    enum Kind: Sendable { case account, card }
}
```

### Payments

```swift
protocol UPIAccountsRepositorying: Sendable {
    func fetchUPIAccounts() async throws -> [UPIAccount]
    func setDefault(id: UUID) async throws
}

protocol BillersRepositorying: Sendable {
    func fetchBillers(category: Biller.Category?) async throws -> [Biller]
    func searchBillers(query: String) async throws -> [Biller]
    func savedBills() async throws -> [SavedBill]
    func fetchBill(consumerNumber: String, billerID: UUID) async throws -> SavedBill
}

protocol OperatorsRepositorying: Sendable {
    func operators(for kind: MobileOperator.ConnectionKind) async throws -> [MobileOperator]
    func detectOperator(phoneNumber: String) async throws -> MobileOperator?
    func plans(for operatorID: UUID, category: RechargePlan.Category?) async throws -> [RechargePlan]
}

protocol MandatesRepositorying: Sendable {
    func fetchMandates() async throws -> [AutopayMandate]
    func create(_ mandate: AutopayMandate) async throws -> AutopayMandate
    func revoke(id: UUID) async throws
}

protocol PaymentsRepositorying: Sendable {
    func history(filter: Filter) async throws -> [PaymentReceipt]
    func receipt(id: UUID) async throws -> PaymentReceipt
    struct Filter: Sendable { var dateRange: DateInterval?; var kinds: [PaymentIntent.Kind]; var accountIDs: [UUID] }
}
```

### Wealth

```swift
protocol PortfolioRepositorying: Sendable {
    func snapshot() async throws -> PortfolioSnapshot
    func netWorthHistory(days: Int) async throws -> [BalancePoint]
}

protocol HoldingsRepositorying: Sendable {
    func holdings(for assetClass: AssetClass?) async throws -> [Holding]
    func holding(id: UUID) async throws -> Holding
}

protocol NPSRepositorying: Sendable {
    func account() async throws -> NPSAccount?
    func linkAccount(pran: String) async throws -> NPSAccount   // mocked consent
}

protocol EPFRepositorying: Sendable {
    func account() async throws -> EPFAccount?
    func linkAccount(uan: String) async throws -> EPFAccount    // mocked consent
}

protocol SIPsRepositorying: Sendable {
    func fetchSIPs() async throws -> [SIP]
    func pause(id: UUID) async throws
    func resume(id: UUID) async throws
    func cancel(id: UUID) async throws
}

protocol GoalsRepositorying: Sendable {
    func fetchGoals() async throws -> [FinancialGoal]
    func upsert(_ goal: FinancialGoal) async throws -> FinancialGoal
    func delete(id: UUID) async throws
}
```

### Travel

```swift
protocol TrainsRepositorying: Sendable {
    func searchStations(query: String) async throws -> [TrainStation]
    func search(query: TrainSearchQuery) async throws -> [TrainOption]
    func book(optionID: UUID, classCode: String, passengers: [String]) async throws -> TravelBooking
}

protocol FlightsRepositorying: Sendable {
    func searchAirports(query: String) async throws -> [Airport]
    func search(query: FlightSearchQuery) async throws -> [FlightOption]
    func book(optionID: UUID, passengers: [String]) async throws -> TravelBooking
}

protocol BookingsRepositorying: Sendable {
    func upcoming() async throws -> [TravelBooking]
    func past() async throws -> [TravelBooking]
    func booking(id: UUID) async throws -> TravelBooking
}
```

### Meta

```swift
protocol NotificationsRepositorying: Sendable {
    func fetchAll() async throws -> [Notification]
    func unreadCount() async throws -> Int
    func markRead(id: UUID) async throws
    func markAllRead() async throws
}

protocol OffersRepositorying: Sendable {
    func activeOffers() async throws -> [Offer]
}
```

## Use cases — grouped by tab

### Home tab

| Use case | Responsibility |
|---|---|
| `LoadHomeSnapshotUseCasing` | Fan-out: `LoadDashboardUseCase` + unread notification count + active offers + upcoming bills |
| `DismissOfferUseCasing` | Hide an offer from Home strip |

### Wealth tab

| Use case | Responsibility |
|---|---|
| `LoadPortfolioUseCasing` | `PortfolioRepository.snapshot()` + net-worth history |
| `LoadHoldingsForClassUseCasing` | Holdings for a given `AssetClass` |
| `LoadHoldingDetailUseCasing` | Holding + price history + related SIPs |
| `LoadSIPsUseCasing` / `PauseSIPUseCasing` / `ResumeSIPUseCasing` / `CancelSIPUseCasing` | SIP list management |
| `LoadGoalsUseCasing` / `UpsertGoalUseCasing` / `DeleteGoalUseCasing` | Goal CRUD |
| `LinkNPSAccountUseCasing` / `LinkEPFAccountUseCasing` | Mocked consent flows |

### Transactions tab

| Use case | Responsibility |
|---|---|
| `ScanQRUseCasing` | Parse QR payload into `PaymentIntent`; validate schema; emit `qrScanned` audit |
| `PayViaUPIUseCasing` | Resolve VPA → execute → `PaymentReceipt`; biometric + attestation |
| `RequestMoneyUseCasing` | UPI collect request |
| `PayBillUseCasing` | Fetch bill → confirm amount → execute; biometric + attestation |
| `RechargeUseCasing` | Execute recharge; biometric |
| `SearchTrainsUseCasing` / `BookTrainUseCasing` | Train flows |
| `SearchFlightsUseCasing` / `BookFlightUseCasing` | Flight flows |
| `LoadTransactionHistoryUseCasing` | Unified filtered list |
| Existing: `SubmitTransferUseCasing`, `OTPUseCasing` | Reused for bank transfer |

### Accounts tab

| Use case | Responsibility |
|---|---|
| `LoadAccountsOverviewUseCasing` | Bank accounts + cards in a single snapshot |
| `LoadCardDetailUseCasing` | Card + last N transactions + statement cycle |
| `RevealCardPANUseCasing` | Biometric-gated; returns full PAN once; auto-masks after 15s (coordinated by VM) |
| `LoadSavedBillsUseCasing` | For bill management view |
| `CreateAutopayMandateUseCasing` / `RevokeAutopayMandateUseCasing` | Mandate CRUD |
| `DownloadStatementUseCasing` | Mocked PDF URL |

### Profile tab

| Use case | Responsibility |
|---|---|
| `LoadProfileUseCasing` | Profile + KYC + preferences |
| `UpdateProfileUseCasing` | Edit with biometric re-auth |
| `UpsertAddressUseCasing` / `DeleteAddressUseCasing` / `SetPrimaryAddressUseCasing` | Address CRUD |
| `ManageBeneficiariesUseCasing` | Add / favourite / delete |
| `UpdatePreferencesUseCasing` | Toggle hide-amounts, lock timer, etc. |
| `ExportDataUseCasing` | Mocked — returns a fake job ID |
| `DeleteAccountUseCasing` | Mocked — double-confirm flow |
| Existing: `RotateKeyUseCasing` | Reused in Security sub-section |

## Persistence strategy

- **All new persisted entities** are stored via `SecureStoreActor` (existing). New entities register via a small `SecureStoreNamespace` enum addition (`.billers`, `.cards`, `.portfolio`, `.holdings`, `.beneficiaries`, `.preferences`, `.notifications`, `.bookings`, `.mandates`).
- **Write pattern**: entity → `Codable` → `CryptoService.seal(data)` → store keyed blob.
- **Read pattern**: fetch blob → `CryptoService.open(blob)` → decode.
- **Fixtures**: bundled JSON under `Data/Fixtures/` is decrypted-at-rest in bundle (non-sensitive demo data) but **sealed** upon first load into `SecureStoreActor`, so runtime behaviour matches production.

## Fixture data plan

Mocked JSON files to create (one per domain):

| File | Contents |
|---|---|
| `BillersFixture.json` | ~60 billers across all categories; biased to India (BESCOM, MSEDCL, MTNL, etc.) |
| `OperatorsFixture.json` | 4 operators × prepaid/postpaid plans (~30 plans total) |
| `PortfolioFixture.json` | 8 stocks + 6 MF schemes + 1 NPS + 1 EPF + 2 FDs + 1 gold holding + 3 SIPs + 2 goals |
| `CardsFixture.json` | 3 credit cards with varying gradients, networks, issuers |
| `BeneficiariesFixture.json` | 8 beneficiaries (mix of UPI / bank / contact) |
| `TravelFixture.json` | Stations (top 30 Indian), airports (top 20 Indian), trains (~12 IR routes), flights (~20 OD pairs) |
| `NotificationsFixture.json` | 10 notifications, mix of kinds, ~4 unread |
| `OffersFixture.json` | 4 offers (recharge cashback, bill discount, travel offer, wealth onboarding) |
| `ProfileFixture.json` | Demo user (Rohan Sharma) with KYC = .full |
| `AddressesFixture.json` | 2 addresses (home + office) |
| `MandatesFixture.json` | 2 active mandates (electricity autopay, credit card autopay) |

Seeded on first launch into `SecureStoreActor`; re-seed available via a Debug menu in Profile (stretch).

## Money formatting addendum

Add to [Money.swift](../FinVault/FinVault/Shared/Money.swift):

- `formatted(style: .compact)` — `₹1,23,456` (Indian grouping)
- `formatted(style: .full)` — `₹1,23,456.78`
- `formatted(style: .masked)` — `₹••••••`
- `accessibilityReadout()` — `"One lakh twenty three thousand four hundred fifty six rupees"`

Uses `NumberFormatter(locale: Locale(identifier: "en_IN"))`; no new dependencies.

## Open questions

1. Store holdings' price history inline on `Holding` (90 days ~ 90 × 16 bytes = 1.5KB per holding) or separately (`HoldingsRepository.priceHistory(id:)`)? (Default: inline; moves to separate if >20 holdings common.)
2. Card PAN full-value storage: Keychain under biometric ACL, or never stored (always fetched from Remote)? (Default: Keychain for demo; never-stored for real.)
3. Travel booking PNR issuance — mock a fake 10-character PNR or show "Booking reference: FV-2026-000123" format? (Default: IR-style 10-digit for trains, airline-ref for flights.)
