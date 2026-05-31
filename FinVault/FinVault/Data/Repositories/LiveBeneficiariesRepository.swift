import Foundation

struct LiveBeneficiariesRepository: BeneficiariesRepositorying {
    private let apiClient: NetworkClient

    init(apiClient: NetworkClient) {
        self.apiClient = apiClient
    }

    func recentPayees(limit: Int) async throws -> [Beneficiary] {
        let all: [Beneficiary] = try await apiClient.request(ProfileEndpoint.fetchBeneficiaries)
        return Array(all.prefix(limit))
    }

    func fetchAll() async throws -> [Beneficiary] {
        try await apiClient.request(ProfileEndpoint.fetchBeneficiaries)
    }

    func add(_ beneficiary: Beneficiary) async throws {
        try await apiClient.requestVoid(ProfileEndpoint.addBeneficiary(beneficiary))
    }

    func update(_ beneficiary: Beneficiary) async throws {
        try await apiClient.requestVoid(ProfileEndpoint.updateBeneficiary(beneficiary))
    }

    func remove(id: UUID) async throws {
        try await apiClient.requestVoid(ProfileEndpoint.removeBeneficiary(id: id))
    }

    func setFavourite(id: UUID, isFavourite: Bool) async throws {
        try await apiClient.requestVoid(ProfileEndpoint.setFavouriteBeneficiary(id: id, isFavourite: isFavourite))
    }
}
