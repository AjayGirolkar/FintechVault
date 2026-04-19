import Foundation

protocol UnlockUseCasing: Sendable {
    func availability() -> BiometricAvailability
    func unlock() async throws
    func lockoutRemaining() throws -> TimeInterval
}

struct UnlockUseCase: UnlockUseCasing {
    let biometricAuthenticator: any BiometricAuthenticating
    let auditLog: any AuditLogRepositorying

    func availability() -> BiometricAvailability {
        biometricAuthenticator.availability()
    }

    func unlock() async throws {
        do {
            try await biometricAuthenticator.authenticate(reason: "Unlock FinVault")
            try? await auditLog.append(.init(
                id: UUID(), timestamp: Date(),
                kind: .biometricUnlockSucceeded, outcome: .success,
                detail: nil
            ))
        } catch {
            try? await auditLog.append(.init(
                id: UUID(), timestamp: Date(),
                kind: .biometricUnlockFailed, outcome: .failure,
                detail: nil
            ))
            throw error
        }
    }

    func lockoutRemaining() throws -> TimeInterval {
        try biometricAuthenticator.lockoutRemaining()
    }
}
