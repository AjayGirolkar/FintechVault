import Foundation

struct LiveOffersRepository: OffersRepositorying {
    private let apiClient: NetworkClient

    init(apiClient: NetworkClient) {
        self.apiClient = apiClient
    }

    func activeOffers(limit: Int) async throws -> [Offer] {
        let all: [Offer] = try await apiClient.request(PaymentsEndpoint.activeOffers(limit: limit))
        return Array(all.prefix(limit))
    }
}
