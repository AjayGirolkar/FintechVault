import Foundation

protocol RotateKeyUseCasing: Sendable {
    func execute() async throws
}

struct RotateKeyUseCase: RotateKeyUseCasing {
    let cryptoService: any CryptoServicing
    let auditLog: any AuditLogRepositorying

    func execute() async throws {
        try cryptoService.rotateKey()
        try await auditLog.append(.init(
            id: UUID(), timestamp: Date(),
            kind: .keyRotated, outcome: .success,
            detail: nil
        ))
    }
}
