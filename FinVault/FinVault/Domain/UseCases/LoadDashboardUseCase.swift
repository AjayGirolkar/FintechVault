import Foundation

struct DashboardSnapshot: Sendable, Equatable {
    let accounts: [Account]
    let netWorth: Money
    let netWorthTrend: [BalancePoint]
}

protocol LoadDashboardUseCasing: Sendable {
    func execute() async throws -> DashboardSnapshot
}

struct LoadDashboardUseCase: LoadDashboardUseCasing {
    let accountsRepository: any AccountsRepositorying

    func execute() async throws -> DashboardSnapshot {
        let accounts = try await accountsRepository.fetchAccounts()
        let trend = try await accountsRepository.netWorthHistory(days: 30)
        let total = accounts.reduce(Money.zero) { partial, account in
            partial + account.balance
        }
        return DashboardSnapshot(accounts: accounts, netWorth: total, netWorthTrend: trend)
    }
}
