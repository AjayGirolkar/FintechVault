import Foundation

protocol LoadAccountsOverviewUseCasing: Sendable {
    func execute() async throws -> AccountsOverview
}

struct LoadAccountsOverviewUseCase: LoadAccountsOverviewUseCasing {
    let accountsRepository: any AccountsRepositorying
    let cardsRepository: any CardsRepositorying
    let billersRepository: any BillersRepositorying
    let mandatesRepository: any MandatesRepositorying

    func execute() async throws -> AccountsOverview {
        async let accounts = accountsRepository.fetchAccounts()
        async let cards = cardsRepository.fetchAll()
        async let bills = billersRepository.savedBills()
        async let mandates = mandatesRepository.fetchAll()

        let (resolvedAccounts, resolvedCards, resolvedBills, resolvedMandates) =
            try await (accounts, cards, bills, mandates)

        let activeMandates = resolvedMandates.filter { $0.status == .active }
        return AccountsOverview(
            accounts: resolvedAccounts,
            creditCards: resolvedCards,
            savedBills: resolvedBills,
            mandatesCount: activeMandates.count
        )
    }
}
