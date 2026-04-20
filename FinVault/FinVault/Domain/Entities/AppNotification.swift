import Foundation

struct AppNotification: Identifiable, Sendable, Equatable {
    enum DeepLink: Sendable, Equatable, Hashable {
        case wealth
        case transactions
        case accounts
        case profile
        case none
    }

    let id: UUID
    let title: String
    let body: String
    let timestamp: Date
    let isRead: Bool
    let deepLink: DeepLink
}

