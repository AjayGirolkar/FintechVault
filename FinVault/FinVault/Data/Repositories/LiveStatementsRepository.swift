import Foundation

struct LiveStatementsRepository: StatementsRepositorying {
    private let apiClient: APIClient

    init(apiClient: APIClient) {
        self.apiClient = apiClient
    }

    func fetchStatements(for ownerID: UUID) async throws -> [Statement] {
        try await apiClient.request(CardsEndpoint.statements(ownerID: ownerID))
    }
}
