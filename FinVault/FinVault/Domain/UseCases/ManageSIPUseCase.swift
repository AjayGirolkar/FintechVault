import Foundation

protocol PauseSIPUseCasing: Sendable {
    func execute(sipID: UUID) async throws -> SIP
}

protocol ResumeSIPUseCasing: Sendable {
    func execute(sipID: UUID) async throws -> SIP
}

protocol CancelSIPUseCasing: Sendable {
    func execute(sipID: UUID) async throws -> SIP
}

struct PauseSIPUseCase: PauseSIPUseCasing {
    let sipsRepository: any SIPsRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let auditLog: any AuditLogRepositorying

    func execute(sipID: UUID) async throws -> SIP {
        do {
            try await biometricAuthenticator.authenticate(reason: "Pause this SIP")
        } catch {
            throw VaultError.biometric(.authenticationFailed)
        }
        let sip = try await sipsRepository.updateStatus(.paused, sipID: sipID)
        try? await auditLog.append(AuditEvent(id: UUID(), timestamp: Date(), kind: .sipPaused, outcome: .success, detail: sipID.uuidString))
        return sip
    }
}

struct ResumeSIPUseCase: ResumeSIPUseCasing {
    let sipsRepository: any SIPsRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let auditLog: any AuditLogRepositorying

    func execute(sipID: UUID) async throws -> SIP {
        do {
            try await biometricAuthenticator.authenticate(reason: "Resume this SIP")
        } catch {
            throw VaultError.biometric(.authenticationFailed)
        }
        let sip = try await sipsRepository.updateStatus(.active, sipID: sipID)
        try? await auditLog.append(AuditEvent(id: UUID(), timestamp: Date(), kind: .sipResumed, outcome: .success, detail: sipID.uuidString))
        return sip
    }
}

struct CancelSIPUseCase: CancelSIPUseCasing {
    let sipsRepository: any SIPsRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let auditLog: any AuditLogRepositorying

    func execute(sipID: UUID) async throws -> SIP {
        do {
            try await biometricAuthenticator.authenticate(reason: "Cancel this SIP")
        } catch {
            throw VaultError.biometric(.authenticationFailed)
        }
        let sip = try await sipsRepository.updateStatus(.cancelled(on: Date()), sipID: sipID)
        try? await auditLog.append(AuditEvent(id: UUID(), timestamp: Date(), kind: .sipCancelled, outcome: .success, detail: sipID.uuidString))
        return sip
    }
}
