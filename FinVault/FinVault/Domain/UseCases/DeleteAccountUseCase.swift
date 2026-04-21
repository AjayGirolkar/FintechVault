import Foundation

protocol DeleteAccountUseCasing: Sendable {
    func fetchBlockingDues() async throws -> [String]
    func finalDelete() async throws
}

struct DeleteAccountUseCase: DeleteAccountUseCasing {
    let profileRepository: any UserProfileRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let auditLog: any AuditLogRepositorying

    func fetchBlockingDues() async throws -> [String] {
        // Mocked: return fixture outstanding dues
        return ["HDFC Credit card ₹12,340"]
    }

    func finalDelete() async throws {
        try await biometricAuthenticator.authenticate(
            reason: "Authenticate to permanently delete your account."
        )
        let event = AuditEvent(
            id: UUID(), timestamp: Date(),
            kind: .accountDeletionRequested, outcome: .info,
            detail: nil
        )
        try await auditLog.append(event)
        try await profileRepository.deleteAllData()
    }
}
