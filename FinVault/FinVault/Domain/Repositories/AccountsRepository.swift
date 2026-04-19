import Foundation

protocol AccountsRepositorying: Sendable {
    func fetchAccounts() async throws -> [Account]
    func balanceHistory(for accountID: UUID, days: Int) async throws -> [BalancePoint]
    func netWorthHistory(days: Int) async throws -> [BalancePoint]
    func applyTransfer(from sourceID: UUID, to destinationID: UUID, amount: Money) async throws
}
