import Foundation

protocol CreateAutopayMandateUseCasing: Sendable {
    func execute(_ request: NewMandateRequest) async throws -> AutopayMandate
}

struct CreateAutopayMandateUseCase: CreateAutopayMandateUseCasing {
    let mandatesRepository: any MandatesRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let auditLog: any AuditLogRepositorying

    func execute(_ request: NewMandateRequest) async throws -> AutopayMandate {
        guard request.maxAmount.amount > 0 else {
            throw VaultError.validation(.amountNonPositive)
        }
        try await biometricAuthenticator.authenticate(
            reason: "Authenticate to create an autopay mandate."
        )
        let mandate = try await mandatesRepository.create(request)
        let event = AuditEvent(
            id: UUID(), timestamp: Date(),
            kind: .autopayCreated, outcome: .success,
            detail: mandate.billerName
        )
        try await auditLog.append(event)
        return mandate
    }
}
