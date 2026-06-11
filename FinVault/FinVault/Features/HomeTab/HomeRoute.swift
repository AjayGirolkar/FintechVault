import Foundation

enum HomeRoute: Hashable {
    case root
    case notificationsList
    case notificationDetail(id: UUID)
    case spendingInsights
}

