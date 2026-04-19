import Foundation

struct MockAccountsRepository: AccountsRepositorying {
    let store: SecureStoreActor

    func fetchAccounts() async throws -> [Account] {
        await store.seedIfNeeded { DemoSeed.make() }
        return await store.allAccounts()
    }

    func balanceHistory(for accountID: UUID, days: Int) async throws -> [BalancePoint] {
        await store.seedIfNeeded { DemoSeed.make() }
        let all = await store.balanceHistory(for: accountID)
        return Array(all.suffix(days))
    }

    func netWorthHistory(days: Int) async throws -> [BalancePoint] {
        await store.seedIfNeeded { DemoSeed.make() }
        let all = await store.netWorthHistory()
        return Array(all.suffix(days))
    }

    func applyTransfer(from sourceID: UUID, to destinationID: UUID, amount: Money) async throws {
        await store.seedIfNeeded { DemoSeed.make() }
        try await store.applyTransfer(from: sourceID, to: destinationID, amount: amount)
    }
}
