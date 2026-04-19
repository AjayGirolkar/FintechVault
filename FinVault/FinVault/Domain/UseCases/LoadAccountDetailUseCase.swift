import Foundation

struct AccountDetail: Sendable, Equatable {
    let account: Account
    let history: [BalancePoint]
    let transactions: [Transaction]
}

protocol LoadAccountDetailUseCasing: Sendable {
    func execute(accountID: UUID) async throws -> AccountDetail
}

struct LoadAccountDetailUseCase: LoadAccountDetailUseCasing {
    let accountsRepository: any AccountsRepositorying
    let transactionsRepository: any TransactionsRepositorying

    func execute(accountID: UUID) async throws -> AccountDetail {
        let accounts = try await accountsRepository.fetchAccounts()
        guard let account = accounts.first(where: { $0.id == accountID }) else {
            throw VaultError.validation(.unknown)
        }
        let history = try await accountsRepository.balanceHistory(for: accountID, days: 30)
        let transactions = try await transactionsRepository.transactions(for: accountID, limit: 25)
        return AccountDetail(account: account, history: history, transactions: transactions)
    }
}
