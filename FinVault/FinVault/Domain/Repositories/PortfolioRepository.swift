import Foundation

protocol PortfolioRepositorying: Sendable {
    func fetchSnapshot() async throws -> PortfolioSnapshot
}
