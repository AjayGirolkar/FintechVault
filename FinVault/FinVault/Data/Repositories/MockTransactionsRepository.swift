import Foundation

struct MockTransactionsRepository: TransactionsRepositorying {
    let store: SecureStoreActor

    func transactions(for accountID: UUID, limit: Int) async throws -> [Transaction] {
        await store.seedIfNeeded { DemoSeed.make() }
        let all = await store.transactions(for: accountID)
        return Array(all.prefix(limit))
    }

    func append(_ transaction: Transaction) async throws {
        await store.appendTransaction(transaction)
    }
}
