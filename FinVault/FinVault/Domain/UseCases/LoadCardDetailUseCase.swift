import Foundation

protocol LoadCardDetailUseCasing: Sendable {
    func execute(cardID: UUID) async throws -> CardDetail
}

struct LoadCardDetailUseCase: LoadCardDetailUseCasing {
    let cardsRepository: any CardsRepositorying

    func execute(cardID: UUID) async throws -> CardDetail {
        guard let card = try await cardsRepository.fetchDetail(id: cardID) else {
            throw VaultError.accounts(.cardNotFound)
        }
        let txns = try await cardsRepository.recentTransactions(cardID: cardID, limit: 10)
        return CardDetail(card: card, recentTransactions: txns)
    }
}
