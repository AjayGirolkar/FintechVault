import Foundation

struct LiveSIPsRepository: SIPsRepositorying {
    private let apiClient: NetworkClient

    init(apiClient: NetworkClient) {
        self.apiClient = apiClient
    }

    func fetchAll() async throws -> [SIP] {
        try await apiClient.request(PortfolioEndpoint.sips)
    }

    func fetchDetail(sipID: UUID) async throws -> SIP {
        let all: [SIP] = try await apiClient.request(PortfolioEndpoint.sips)
        guard let sip = all.first(where: { $0.id == sipID }) else {
            throw VaultError.validation(.unknown)
        }
        return sip
    }

    func updateStatus(_ status: SIP.Status, sipID: UUID) async throws -> SIP {
        try await apiClient.request(PortfolioEndpoint.updateSIPStatus(sipID: sipID, status: status))
    }
}
