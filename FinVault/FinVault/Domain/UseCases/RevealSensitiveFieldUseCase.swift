import Foundation

protocol RevealSensitiveFieldUseCasing: Sendable {
    func execute(field: SensitiveField, profile: UserProfile) async throws -> String
}

struct RevealSensitiveFieldUseCase: RevealSensitiveFieldUseCasing {
    let biometricAuthenticator: any BiometricAuthenticating
    let auditLog: any AuditLogRepositorying

    func execute(field: SensitiveField, profile: UserProfile) async throws -> String {
        let reason: String
        let auditKind: AuditEvent.Kind
        let plaintext: String

        switch field {
        case .pan:
            reason = "Authenticate to reveal your PAN."
            auditKind = .cardPANRevealed
            plaintext = profile.pan.plaintext
        case .aadhaar:
            reason = "Authenticate to reveal your Aadhaar number."
            auditKind = .aadhaarRevealed
            plaintext = profile.aadhaar.plaintext
        }

        try await biometricAuthenticator.authenticate(reason: reason)
        let event = AuditEvent(
            id: UUID(), timestamp: Date(),
            kind: auditKind, outcome: .success,
            detail: nil
        )
        try await auditLog.append(event)
        return plaintext
    }
}
