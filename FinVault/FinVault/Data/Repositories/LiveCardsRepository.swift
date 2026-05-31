import Foundation

struct LiveCardsRepository: CardsRepositorying {
    private let apiClient: NetworkClient

    init(apiClient: NetworkClient) {
        self.apiClient = apiClient
    }

    func fetchAll() async throws -> [CreditCard] {
        try await apiClient.request(CardsEndpoint.list)
    }

    func fetchDetail(id: UUID) async throws -> CreditCard? {
        let all: [CreditCard] = try await apiClient.request(CardsEndpoint.list)
        return all.first { $0.id == id }
    }

    func fetchPAN(cardID: UUID) async throws -> String {
        let response: PANResponse = try await apiClient.request(CardsEndpoint.pan(cardID: cardID))
        return response.pan
    }

    func recentTransactions(cardID: UUID, limit: Int) async throws -> [Transaction] {
        let all: [Transaction] = try await apiClient.request(
            CardsEndpoint.cardTransactions(cardID: cardID, limit: limit)
        )
        return Array(all.prefix(limit))
    }
}

private struct PANResponse: Decodable, Sendable {
    let pan: String
}
