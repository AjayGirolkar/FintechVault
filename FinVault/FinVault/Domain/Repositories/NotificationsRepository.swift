import Foundation

protocol NotificationsRepositorying: Sendable {
    func unreadCount() async throws -> Int
    func fetchAll() async throws -> [AppNotification]
    func markRead(id: UUID) async throws
    func markAllRead() async throws
}

