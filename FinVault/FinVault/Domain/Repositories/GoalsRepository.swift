import Foundation

protocol GoalsRepositorying: Sendable {
    func fetchAll() async throws -> [FinancialGoal]
    func upsert(_ goal: FinancialGoal) async throws -> FinancialGoal
    func delete(goalID: UUID) async throws
}
