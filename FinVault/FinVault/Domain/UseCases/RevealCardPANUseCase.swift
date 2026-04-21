import Foundation

protocol RevealCardPANUseCasing: Sendable {
    func execute(cardID: UUID) async throws -> String
}

struct RevealCardPANUseCase: RevealCardPANUseCasing {
    let cardsRepository: any CardsRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let auditLog: any AuditLogRepositorying

    func execute(cardID: UUID) async throws -> String {
        try await biometricAuthenticator.authenticate(
            reason: "Authenticate to reveal your card number."
        )
        let pan = try await cardsRepository.fetchPAN(cardID: cardID)
        let event = AuditEvent(
            id: UUID(), timestamp: Date(),
            kind: .cardPANRevealed, outcome: .success,
            detail: nil
        )
        try await auditLog.append(event)
        return pan
    }
}
