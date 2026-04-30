import Foundation

struct LivePortfolioRepository: PortfolioRepositorying {
    private let apiClient: APIClient

    init(apiClient: APIClient) {
        self.apiClient = apiClient
    }

    func fetchSnapshot() async throws -> PortfolioSnapshot {
        try await apiClient.request(PortfolioEndpoint.snapshot)
    }
}
