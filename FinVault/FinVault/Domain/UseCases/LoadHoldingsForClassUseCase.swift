import Foundation

protocol LoadHoldingsForClassUseCasing: Sendable {
    func execute(assetClass: AssetClass) async throws -> [Holding]
}

struct LoadHoldingsForClassUseCase: LoadHoldingsForClassUseCasing {
    let repository: any HoldingsRepositorying

    func execute(assetClass: AssetClass) async throws -> [Holding] {
        try await repository.fetchHoldings(for: assetClass)
    }
}
