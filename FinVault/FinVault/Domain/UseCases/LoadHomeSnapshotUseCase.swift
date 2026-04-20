import Foundation

protocol LoadHomeSnapshotUseCasing: Sendable {
    func execute(now: Date) async throws -> HomeSnapshot
}

struct LoadHomeSnapshotUseCase: LoadHomeSnapshotUseCasing {
    let loadDashboard: any LoadDashboardUseCasing
    let billersRepository: any BillersRepositorying
    let beneficiariesRepository: any BeneficiariesRepositorying
    let offersRepository: any OffersRepositorying
    let notificationsRepository: any NotificationsRepositorying

    func execute(now: Date = Date()) async throws -> HomeSnapshot {
        async let dashboardTask = loadDashboard.execute()
        async let billsTask = billersRepository.savedBills()
        async let payeesTask = beneficiariesRepository.recentPayees(limit: 5)
        async let offersTask = offersRepository.activeOffers(limit: 3)
        async let unreadTask = notificationsRepository.unreadCount()

        let dashboard = try await dashboardTask
        let unread = try await unreadTask
        let bills = try await billsTask
        let payees = try await payeesTask
        let offers = try await offersTask

        let greeting = Greeting.make(for: now)
        let avatarInitials = Greeting.defaultInitials

        let (delta, percent) = DeltaCalculator.dayDelta(from: dashboard.netWorthTrend, fallbackTotal: dashboard.netWorth)

        let upcoming = bills
            .sorted { $0.dueDate < $1.dueDate }
            .filter { $0.dueDate >= now && $0.dueDate <= now.addingTimeInterval(7 * 24 * 60 * 60) }
        let upcomingTop = Array(upcoming.prefix(3))

        return HomeSnapshot(
            greeting: greeting,
            avatarInitials: avatarInitials,
            unreadNotifications: unread,
            netWorth: dashboard.netWorth,
            netWorthDelta: delta,
            netWorthDeltaPercent: percent,
            netWorthTrend: dashboard.netWorthTrend,
            accounts: Array(dashboard.accounts.prefix(3)),
            upcomingBills: upcomingTop,
            recentPayees: payees,
            offers: offers
        )
    }
}

private enum Greeting {
    static let defaultInitials = "RS"

    static func make(for now: Date, calendar: Calendar = .current) -> String {
        let hour = calendar.component(.hour, from: now)
        let prefix: String
        switch hour {
        case 5..<12: prefix = "Good morning"
        case 12..<17: prefix = "Good afternoon"
        case 17..<22: prefix = "Good evening"
        default: prefix = "Welcome back"
        }
        return "\(prefix)"
    }
}

private enum DeltaCalculator {
    static func dayDelta(from trend: [BalancePoint], fallbackTotal: Money) -> (Money, Double) {
        guard trend.count >= 2 else { return (.zero, 0) }
        let latest = trend[trend.count - 1].balance
        let previous = trend[trend.count - 2].balance
        let delta = latest - previous
        let baseAmount: Decimal = previous.amount == 0 ? fallbackTotal.amount : previous.amount
        let baseDouble = NSDecimalNumber(decimal: baseAmount).doubleValue
        let deltaDouble = NSDecimalNumber(decimal: delta.amount).doubleValue
        let percent = baseDouble == 0 ? 0 : (deltaDouble / baseDouble) * 100.0
        return (delta, percent)
    }
}
