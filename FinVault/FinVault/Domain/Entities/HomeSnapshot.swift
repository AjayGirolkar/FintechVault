import Foundation

struct HomeSnapshot: Sendable, Equatable {
    let greeting: String
    let avatarInitials: String
    let unreadNotifications: Int

    let netWorth: Money
    let netWorthDelta: Money
    let netWorthDeltaPercent: Double
    let netWorthTrend: [BalancePoint]

    let accounts: [Account]
    let upcomingBills: [SavedBill]
    let recentPayees: [Beneficiary]
    let offers: [Offer]
}

