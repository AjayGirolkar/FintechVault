import Foundation

protocol BeneficiariesRepositorying: Sendable {
    func recentPayees(limit: Int) async throws -> [Beneficiary]
    func fetchAll() async throws -> [Beneficiary]
    func add(_ beneficiary: Beneficiary) async throws
    func update(_ beneficiary: Beneficiary) async throws
    func remove(id: UUID) async throws
    func setFavourite(id: UUID, isFavourite: Bool) async throws
}

