import Foundation
@testable import FinVault

// MARK: - Fixtures

enum SmartSearchFixtures {
    static let account = UUID()

    static func txn(
        merchant: String,
        amount: Decimal,
        direction: Transaction.Direction = .debit,
        daysAgo: Int = 0
    ) -> Transaction {
        Transaction(
            id: UUID(),
            accountID: account,
            date: Calendar.current.date(byAdding: .day, value: -daysAgo, to: .now) ?? .now,
            merchant: merchant,
            memo: nil,
            amount: Money(amount: amount),
            direction: direction
        )
    }

    static let mixed: [Transaction] = [
        txn(merchant: "Swiggy", amount: 540, daysAgo: 2),
        txn(merchant: "Amazon", amount: 1200, daysAgo: 5),
        txn(merchant: "Uber", amount: 230, daysAgo: 1),
        txn(merchant: "BigBasket", amount: 980, daysAgo: 10),
        txn(merchant: "Acme Salary", amount: 90000, direction: .credit, daysAgo: 3)
    ]
}

// MARK: - Mock transactions repository

final class MockSmartSearchTransactionsRepo: TransactionsRepositorying, @unchecked Sendable {
    let rows: [Transaction]
    private(set) var lastLimit: Int?

    init(rows: [Transaction]) { self.rows = rows }

    func transactions(for accountID: UUID, limit: Int) async throws -> [Transaction] {
        lastLimit = limit
        return rows
    }
    func append(_ transaction: Transaction) async throws {}
}

// MARK: - Mock accounts repository

final class MockSmartSearchAccountsRepo: AccountsRepositorying, @unchecked Sendable {
    let accounts: [Account]
    init(accounts: [Account]) { self.accounts = accounts }

    func fetchAccounts() async throws -> [Account] { accounts }
    func balanceHistory(for accountID: UUID, days: Int) async throws -> [BalancePoint] { [] }
    func netWorthHistory(days: Int) async throws -> [BalancePoint] { [] }
    func applyTransfer(from sourceID: UUID, to destinationID: UUID, amount: Money) async throws {}
}

// MARK: - Stub AI client

/// Deterministic stand-in for ClaudeToolUseClient: runs the tool with a preset query,
/// emits preset text, no network.
struct StubSmartSearchClient: SmartSearchAIClienting {
    var query: TransactionQuery?
    var answerText: String = "Done."
    var error: AIError?

    func answer(
        query: String,
        runTool: @Sendable (TransactionQuery) async throws -> String,
        onText: @Sendable @escaping (String) -> Void
    ) async throws -> TransactionQuery? {
        if let error { throw error }
        if let chosen = self.query {
            _ = try await runTool(chosen)
        }
        onText(answerText)
        return self.query
    }
}
