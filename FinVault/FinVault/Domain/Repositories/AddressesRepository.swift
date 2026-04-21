import Foundation

protocol AddressesRepositorying: Sendable {
    func fetchAll() async throws -> [Address]
    func upsert(_ address: Address) async throws
    func delete(id: UUID) async throws
    func setPrimary(id: UUID) async throws
}
