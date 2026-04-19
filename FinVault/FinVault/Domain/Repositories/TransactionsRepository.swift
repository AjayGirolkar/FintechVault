import Foundation

protocol TransactionsRepositorying: Sendable {
    func transactions(for accountID: UUID, limit: Int) async throws -> [Transaction]
    func append(_ transaction: Transaction) async throws
}
