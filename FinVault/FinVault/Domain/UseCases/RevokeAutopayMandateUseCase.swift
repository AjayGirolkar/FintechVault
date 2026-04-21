import Foundation

protocol RevokeAutopayMandateUseCasing: Sendable {
    func execute(mandateID: UUID) async throws
}

struct RevokeAutopayMandateUseCase: RevokeAutopayMandateUseCasing {
    let mandatesRepository: any MandatesRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let auditLog: any AuditLogRepositorying

    func execute(mandateID: UUID) async throws {
        try await biometricAuthenticator.authenticate(
            reason: "Authenticate to revoke this autopay mandate."
        )
        try await mandatesRepository.revoke(id: mandateID)
        let event = AuditEvent(
            id: UUID(), timestamp: Date(),
            kind: .autopayRevoked, outcome: .success,
            detail: nil
        )
        try await auditLog.append(event)
    }
}
