import Foundation

enum NotificationsEndpoint: Endpoint {
    case fetchAll
    case unreadCount
    case markRead(id: UUID)
    case markAllRead

    var path: String {
        switch self {
        case .fetchAll:              return "/api/v1/notifications"
        case .unreadCount:           return "/api/v1/notifications/unread-count"
        case .markRead(let id):      return "/api/v1/notifications/\(id)/read"
        case .markAllRead:           return "/api/v1/notifications/read-all"
        }
    }

    var method: HTTPMethod {
        switch self {
        case .fetchAll, .unreadCount: return .get
        case .markRead, .markAllRead: return .post
        }
    }

    var queryItems: [URLQueryItem] { [] }
    var body: Data? { nil }

    var mockJSONFile: String {
        switch self {
        case .fetchAll:              return "notifications"
        case .unreadCount:           return "notifications_unread_count"
        case .markRead, .markAllRead: return "empty_response"
        }
    }
}
