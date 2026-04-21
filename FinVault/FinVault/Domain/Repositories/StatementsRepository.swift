import Foundation

protocol StatementsRepositorying: Sendable {
    func fetchStatements(for ownerID: UUID) async throws -> [Statement]
}
