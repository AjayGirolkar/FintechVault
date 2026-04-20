import Foundation

protocol OffersRepositorying: Sendable {
    func activeOffers(limit: Int) async throws -> [Offer]
}

