import Foundation

protocol RechargeUseCasing: Sendable {
    func execute(planID: UUID, phone: String, sourceAccountID: UUID) async throws -> PaymentReceipt
}

struct RechargeUseCase: RechargeUseCasing {
    let paymentsRepository: any PaymentsRepositorying
    let accountsRepository: any AccountsRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let auditLog: any AuditLogRepositorying

    func execute(planID: UUID, phone: String, sourceAccountID: UUID) async throws -> PaymentReceipt {
        do {
            try await biometricAuthenticator.authenticate(reason: "Authenticate to recharge")
        } catch {
            throw VaultError.payment(.reauthRequired)
        }

        let receipt = try await paymentsRepository.recharge(planID: planID, phone: phone, sourceAccountID: sourceAccountID)

        try await auditLog.append(AuditEvent(
            id: UUID(),
            timestamp: Date(),
            kind: .rechargePurchase,
            outcome: .success,
            detail: "plan=\(planID)"
        ))

        return receipt
    }
}
