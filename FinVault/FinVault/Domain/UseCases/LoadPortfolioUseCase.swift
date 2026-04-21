import Foundation

protocol LoadPortfolioUseCasing: Sendable {
    func execute() async throws -> PortfolioSnapshot
}

struct LoadPortfolioUseCase: LoadPortfolioUseCasing {
    let repository: any PortfolioRepositorying

    func execute() async throws -> PortfolioSnapshot {
        try await repository.fetchSnapshot()
    }
}
