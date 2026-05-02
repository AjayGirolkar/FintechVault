import Foundation

/// Typed cache key constants.
/// Each key uniquely identifies one cacheable response.
enum CacheKey {
    // MARK: Accounts
    static let accounts = "accounts"
    static func balanceHistory(accountID: UUID, days: Int) -> String {
        "balanceHistory_\(accountID)_\(days)"
    }
    static func netWorthHistory(days: Int) -> String { "netWorthHistory_\(days)" }

    // MARK: Transactions
    static func transactions(accountID: UUID, limit: Int) -> String {
        "transactions_\(accountID)_\(limit)"
    }

    // MARK: Portfolio
    static let portfolio = "portfolio"
    static let sips = "sips"
    static let goals = "goals"
    static func holdings(assetClass: String) -> String { "holdings_\(assetClass)" }
    static func holdingDetail(id: UUID) -> String { "holdingDetail_\(id)" }

    // MARK: Cards & Accounts tab
    static let cards = "cards"
    static func cardDetail(id: UUID) -> String { "cardDetail_\(id)" }
    static func cardTransactions(cardID: UUID, limit: Int) -> String {
        "cardTransactions_\(cardID)_\(limit)"
    }
    static let mandates = "mandates"
    static func statements(ownerID: UUID) -> String { "statements_\(ownerID)" }

    // MARK: Billers
    static let billersSaved = "billersSaved"
    static func billers(category: String) -> String { "billers_\(category)" }

    // MARK: Payments
    static let beneficiaries = "beneficiaries"
    static let offers = "offers"

    // MARK: Profile
    static let userProfile = "userProfile"
    static let addresses = "addresses"
    static let paymentPreferences = "paymentPreferences"
    static let supportTickets = "supportTickets"

    // MARK: Notifications
    static let notifications = "notifications"
}
