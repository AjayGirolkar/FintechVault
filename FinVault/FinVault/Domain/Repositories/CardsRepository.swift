import Foundation

protocol CardsRepositorying: Sendable {
    func fetchAll() async throws -> [CreditCard]
    func fetchDetail(id: UUID) async throws -> CreditCard?
    func fetchPAN(cardID: UUID) async throws -> String
    func recentTransactions(cardID: UUID, limit: Int) async throws -> [Transaction]
}
