import Foundation

struct LiveMandatesRepository: MandatesRepositorying {
    private let apiClient: NetworkClient

    init(apiClient: NetworkClient) {
        self.apiClient = apiClient
    }

    func fetchAll() async throws -> [AutopayMandate] {
        try await apiClient.request(CardsEndpoint.mandates)
    }

    func fetchDetail(id: UUID) async throws -> AutopayMandate? {
        let all: [AutopayMandate] = try await apiClient.request(CardsEndpoint.mandates)
        return all.first { $0.id == id }
    }

    func create(_ request: NewMandateRequest) async throws -> AutopayMandate {
        try await apiClient.request(CardsEndpoint.createMandate(request))
    }

    func revoke(id: UUID) async throws {
        try await apiClient.requestVoid(CardsEndpoint.revokeMandate(id: id))
    }
}
