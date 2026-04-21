import Foundation

struct MockCardsRepository: CardsRepositorying {
    static let card1ID = UUID(uuidString: "cccccccc-cccc-cccc-cccc-cccccccccc01")!
    static let card2ID = UUID(uuidString: "cccccccc-cccc-cccc-cccc-cccccccccc02")!
    static let card3ID = UUID(uuidString: "cccccccc-cccc-cccc-cccc-cccccccccc03")!

    private static let calendar = Calendar(identifier: .gregorian)
    private static func days(_ n: Int) -> Date {
        calendar.date(byAdding: .day, value: n, to: calendar.startOfDay(for: Date())) ?? Date()
    }

    static func seed() -> [CreditCard] {
        [
            CreditCard(
                id: card1ID,
                issuer: "HDFC", productName: "Millennia",
                lastFour: "4821",
                expiryMonth: 6, expiryYear: 27,
                network: .visa, gradientHint: .teal,
                outstanding: Money(amount: 12_340),
                availableCredit: Money(amount: 87_660),
                creditLimit: Money(amount: 1_00_000),
                minimumDue: Money(amount: 840),
                totalDue: Money(amount: 12_340),
                dueDate: days(7),
                rewardPoints: 1_820
            ),
            CreditCard(
                id: card2ID,
                issuer: "ICICI", productName: "Amazon Pay",
                lastFour: "9173",
                expiryMonth: 3, expiryYear: 26,
                network: .visa, gradientHint: .cobalt,
                outstanding: Money(amount: 4_290),
                availableCredit: Money(amount: 45_710),
                creditLimit: Money(amount: 50_000),
                minimumDue: Money(amount: 300),
                totalDue: Money(amount: 4_290),
                dueDate: days(12),
                rewardPoints: 3_400
            ),
            CreditCard(
                id: card3ID,
                issuer: "SBI", productName: "SimplyCLICK",
                lastFour: "7201",
                expiryMonth: 11, expiryYear: 28,
                network: .mastercard, gradientHint: .rose,
                outstanding: Money(amount: 0),
                availableCredit: Money(amount: 2_00_000),
                creditLimit: Money(amount: 2_00_000),
                minimumDue: Money(amount: 0),
                totalDue: Money(amount: 0),
                dueDate: days(20),
                rewardPoints: 750
            )
        ]
    }

    private static let panMap: [UUID: String] = [
        card1ID: "4321 5135 5865 4821",
        card2ID: "4729 8834 2210 9173",
        card3ID: "5412 3341 9900 7201"
    ]

    private static func cardTransactions(for cardID: UUID) -> [Transaction] {
        let today = calendar.startOfDay(for: Date())
        func offset(_ d: Int) -> Date { calendar.date(byAdding: .day, value: -d, to: today) ?? today }

        let samples: [(String, String?, Double, Int)] = {
            switch cardID {
            case card1ID:
                return [
                    ("Amazon", "Electronics", 12_499, 0),
                    ("Zomato", "Food delivery", 620, 1),
                    ("Swiggy", "Dinner", 480, 2),
                    ("BookMyShow", "Movie tickets", 840, 3),
                    ("Myntra", "Clothing", 1_990, 4),
                    ("Bigbasket", "Groceries", 1_240, 5),
                    ("Netflix", "Subscription", 649, 7),
                    ("Uber", "Cab", 240, 8),
                    ("Apollo Pharmacy", "Medicines", 380, 9),
                    ("Croma", "Accessories", 599, 11)
                ]
            case card2ID:
                return [
                    ("Amazon", "Prime order", 2_499, 0),
                    ("Amazon", "Books", 459, 2),
                    ("Audible", "Subscription", 199, 5),
                    ("Amazon Fresh", "Groceries", 780, 8)
                ]
            default:
                return []
            }
        }()

        return samples.map { merchant, memo, amount, daysAgo in
            Transaction(
                id: UUID(),
                accountID: cardID,
                date: offset(daysAgo),
                merchant: merchant,
                memo: memo,
                amount: Money(amount: Decimal(amount)),
                direction: .debit
            )
        }
    }

    func fetchAll() async throws -> [CreditCard] {
        Self.seed()
    }

    func fetchDetail(id: UUID) async throws -> CreditCard? {
        Self.seed().first { $0.id == id }
    }

    func fetchPAN(cardID: UUID) async throws -> String {
        guard let pan = Self.panMap[cardID] else {
            throw VaultError.accounts(.cardNotFound)
        }
        return pan
    }

    func recentTransactions(cardID: UUID, limit: Int) async throws -> [Transaction] {
        Array(Self.cardTransactions(for: cardID).prefix(limit))
    }
}
