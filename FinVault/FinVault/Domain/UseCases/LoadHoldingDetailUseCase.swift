import Foundation

protocol LoadHoldingDetailUseCasing: Sendable {
    func execute(holdingID: UUID) async throws -> HoldingDetail
}

struct LoadHoldingDetailUseCase: LoadHoldingDetailUseCasing {
    let repository: any HoldingsRepositorying

    func execute(holdingID: UUID) async throws -> HoldingDetail {
        try await repository.fetchDetail(holdingID: holdingID)
    }
}
