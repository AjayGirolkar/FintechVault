import Foundation

protocol HoldingsRepositorying: Sendable {
    func fetchHoldings(for assetClass: AssetClass) async throws -> [Holding]
    func fetchDetail(holdingID: UUID) async throws -> HoldingDetail
}
