import Foundation

struct LiveUserProfileRepository: UserProfileRepositorying {
    private let apiClient: NetworkClient

    init(apiClient: NetworkClient) {
        self.apiClient = apiClient
    }

    func fetchProfile() async throws -> UserProfile {
        try await apiClient.request(ProfileEndpoint.fetchProfile)
    }

    func updateProfile(_ profile: UserProfile) async throws {
        try await apiClient.requestVoid(ProfileEndpoint.updateProfile(profile))
    }

    func fetchPaymentPreferences() async throws -> PaymentPreferences {
        try await apiClient.request(ProfileEndpoint.fetchPaymentPreferences)
    }

    func updatePaymentPreferences(_ preferences: PaymentPreferences) async throws {
        try await apiClient.requestVoid(ProfileEndpoint.updatePaymentPreferences(preferences))
    }

    func fetchSupportTickets() async throws -> [SupportTicket] {
        try await apiClient.request(ProfileEndpoint.fetchSupportTickets)
    }

    func saveSupportTicket(_ ticket: SupportTicket) async throws {
        try await apiClient.requestVoid(ProfileEndpoint.saveSupportTicket(ticket))
    }

    func deleteAllData() async throws {
        try await apiClient.requestVoid(ProfileEndpoint.deleteAllData)
    }
}
