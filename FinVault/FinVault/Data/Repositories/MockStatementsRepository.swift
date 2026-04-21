import Foundation

struct MockStatementsRepository: StatementsRepositorying {
    private static let calendar = Calendar(identifier: .gregorian)

    static func seed(for ownerID: UUID, ownerName: String) -> [Statement] {
        let today = calendar.startOfDay(for: Date())

        return (0..<6).map { monthsBack in
            let periodEnd = calendar.date(
                byAdding: .month, value: -monthsBack, to: today
            ) ?? today
            let periodStart = calendar.date(
                byAdding: .month, value: -1, to: periodEnd
            ) ?? today

            let baseAmount = Decimal(Int.random(in: 2_000...25_000))
            return Statement(
                id: UUID(),
                ownerID: ownerID,
                ownerName: ownerName,
                periodStart: periodStart,
                periodEnd: periodEnd,
                closingBalance: Money(amount: baseAmount),
                isPDFAvailable: monthsBack > 0
            )
        }
    }

    func fetchStatements(for ownerID: UUID) async throws -> [Statement] {
        let allCards = MockCardsRepository.seed()
        if let card = allCards.first(where: { $0.id == ownerID }) {
            return Self.seed(for: ownerID, ownerName: "\(card.issuer) \(card.productName)")
        }
        return Self.seed(for: ownerID, ownerName: "Account")
    }
}
