import Foundation

struct LiveAddressesRepository: AddressesRepositorying {
    private let apiClient: NetworkClient

    init(apiClient: NetworkClient) {
        self.apiClient = apiClient
    }

    func fetchAll() async throws -> [Address] {
        try await apiClient.request(ProfileEndpoint.fetchAddresses)
    }

    func upsert(_ address: Address) async throws {
        try await apiClient.requestVoid(ProfileEndpoint.upsertAddress(address))
    }

    func delete(id: UUID) async throws {
        try await apiClient.requestVoid(ProfileEndpoint.deleteAddress(id: id))
    }

    func setPrimary(id: UUID) async throws {
        try await apiClient.requestVoid(ProfileEndpoint.setPrimaryAddress(id: id))
    }
}
