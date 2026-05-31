import Foundation

struct LiveNotificationsRepository: NotificationsRepositorying {
    private let apiClient: NetworkClient

    init(apiClient: NetworkClient) {
        self.apiClient = apiClient
    }

    func fetchAll() async throws -> [AppNotification] {
        try await apiClient.request(NotificationsEndpoint.fetchAll)
    }

    func unreadCount() async throws -> Int {
        let response: UnreadCountResponse = try await apiClient.request(NotificationsEndpoint.unreadCount)
        return response.count
    }

    func markRead(id: UUID) async throws {
        try await apiClient.requestVoid(NotificationsEndpoint.markRead(id: id))
    }

    func markAllRead() async throws {
        try await apiClient.requestVoid(NotificationsEndpoint.markAllRead)
    }
}

private struct UnreadCountResponse: Decodable, Sendable {
    let count: Int
}
