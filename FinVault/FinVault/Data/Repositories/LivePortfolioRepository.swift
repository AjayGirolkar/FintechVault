import Foundation

struct LivePortfolioRepository: PortfolioRepositorying {
    private let apiClient: NetworkClient

    init(apiClient: NetworkClient) {
        self.apiClient = apiClient
    }

    func fetchSnapshot() async throws -> PortfolioSnapshot {
        try await apiClient.request(PortfolioEndpoint.snapshot)
    }
}
