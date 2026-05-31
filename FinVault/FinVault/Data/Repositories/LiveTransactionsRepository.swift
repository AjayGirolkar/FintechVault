import Foundation

struct LiveTransactionsRepository: TransactionsRepositorying {
    private let apiClient: NetworkClient

    init(apiClient: NetworkClient) {
        self.apiClient = apiClient
    }

    func transactions(for accountID: UUID, limit: Int) async throws -> [Transaction] {
        let all: [Transaction] = try await apiClient.request(
            TransactionsEndpoint.list(accountID: accountID, limit: limit)
        )
        return Array(all.prefix(limit))
    }

    func append(_ transaction: Transaction) async throws {
        try await apiClient.requestVoid(
            TransactionsEndpoint.append(transaction: transaction)
        )
    }
}
