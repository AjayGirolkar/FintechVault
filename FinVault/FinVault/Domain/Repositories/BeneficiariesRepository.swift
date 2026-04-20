import Foundation

protocol BeneficiariesRepositorying: Sendable {
    func recentPayees(limit: Int) async throws -> [Beneficiary]
}

