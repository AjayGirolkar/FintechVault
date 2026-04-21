import Foundation

protocol LoadStatementsUseCasing: Sendable {
    func execute(ownerID: UUID) async throws -> [Statement]
}

struct LoadStatementsUseCase: LoadStatementsUseCasing {
    let repository: any StatementsRepositorying

    func execute(ownerID: UUID) async throws -> [Statement] {
        try await repository.fetchStatements(for: ownerID)
    }
}
