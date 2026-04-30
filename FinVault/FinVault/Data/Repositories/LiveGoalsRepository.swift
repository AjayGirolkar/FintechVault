import Foundation

struct LiveGoalsRepository: GoalsRepositorying {
    private let apiClient: APIClient

    init(apiClient: APIClient) {
        self.apiClient = apiClient
    }

    func fetchAll() async throws -> [FinancialGoal] {
        try await apiClient.request(PortfolioEndpoint.goals)
    }

    func upsert(_ goal: FinancialGoal) async throws -> FinancialGoal {
        try await apiClient.request(PortfolioEndpoint.upsertGoal(goal))
    }

    func delete(goalID: UUID) async throws {
        try await apiClient.requestVoid(PortfolioEndpoint.deleteGoal(id: goalID))
    }
}
