import Foundation

struct LiveAccountsRepository: AccountsRepositorying {
    private let apiClient: NetworkClient

    init(apiClient: NetworkClient) {
        self.apiClient = apiClient
    }

    func fetchAccounts() async throws -> [Account] {
        try await apiClient.request(AccountsEndpoint.list)
    }

    func balanceHistory(for accountID: UUID, days: Int) async throws -> [BalancePoint] {
        let points: [BalancePoint] = try await apiClient.request(
            AccountsEndpoint.balanceHistory(accountID: accountID, days: days)
        )
        return Array(points.suffix(days))
    }

    func netWorthHistory(days: Int) async throws -> [BalancePoint] {
        let points: [BalancePoint] = try await apiClient.request(
            AccountsEndpoint.netWorthHistory(days: days)
        )
        return Array(points.suffix(days))
    }

    func applyTransfer(from sourceID: UUID, to destinationID: UUID, amount: Money) async throws {
        try await apiClient.requestVoid(
            AccountsEndpoint.applyTransfer(from: sourceID, to: destinationID, amount: amount)
        )
    }
}
