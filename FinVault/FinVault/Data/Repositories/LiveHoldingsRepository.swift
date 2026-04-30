import Foundation

struct LiveHoldingsRepository: HoldingsRepositorying {
    private let apiClient: APIClient

    init(apiClient: APIClient) {
        self.apiClient = apiClient
    }

    func fetchHoldings(for assetClass: AssetClass) async throws -> [Holding] {
        try await apiClient.request(PortfolioEndpoint.holdings(assetClass: assetClass))
    }

    func fetchDetail(holdingID: UUID) async throws -> HoldingDetail {
        try await apiClient.request(PortfolioEndpoint.holdingDetail(id: holdingID))
    }
}
