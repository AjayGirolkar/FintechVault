import Foundation

protocol UpdatePaymentPreferencesUseCasing: Sendable {
    func execute(preferences: PaymentPreferences) async throws
}

struct UpdatePaymentPreferencesUseCase: UpdatePaymentPreferencesUseCasing {
    let profileRepository: any UserProfileRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let auditLog: any AuditLogRepositorying

    func execute(preferences: PaymentPreferences) async throws {
        try await biometricAuthenticator.authenticate(
            reason: "Authenticate to update transaction limits."
        )
        try await profileRepository.updatePaymentPreferences(preferences)
        let event = AuditEvent(
            id: UUID(), timestamp: Date(),
            kind: .paymentLimitsChanged, outcome: .success,
            detail: nil
        )
        try await auditLog.append(event)
    }
}
