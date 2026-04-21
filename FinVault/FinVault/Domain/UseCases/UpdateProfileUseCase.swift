import Foundation

protocol UpdateProfileUseCasing: Sendable {
    func execute(profile: UserProfile) async throws
}

struct UpdateProfileUseCase: UpdateProfileUseCasing {
    let profileRepository: any UserProfileRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let auditLog: any AuditLogRepositorying

    func execute(profile: UserProfile) async throws {
        try await biometricAuthenticator.authenticate(
            reason: "Authenticate to update your profile."
        )
        try await profileRepository.updateProfile(profile)
        let event = AuditEvent(
            id: UUID(), timestamp: Date(),
            kind: .profileEdited, outcome: .success,
            detail: nil
        )
        try await auditLog.append(event)
    }
}
