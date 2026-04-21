import Foundation

protocol RequestMoneyUseCasing: Sendable {
    func execute(fromVPA: String, amount: Money, note: String?) async throws -> PaymentReceipt
}

struct RequestMoneyUseCase: RequestMoneyUseCasing {
    let paymentsRepository: any PaymentsRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let auditLog: any AuditLogRepositorying

    func execute(fromVPA: String, amount: Money, note: String?) async throws -> PaymentReceipt {
        guard amount > Money(amount: 0) else {
            throw VaultError.validation(.amountNonPositive)
        }

        do {
            try await biometricAuthenticator.authenticate(reason: "Authenticate to send collect request")
        } catch {
            throw VaultError.payment(.reauthRequired)
        }

        let receipt = try await paymentsRepository.requestMoney(fromVPA: fromVPA, amount: amount, note: note)

        try await auditLog.append(AuditEvent(
            id: UUID(),
            timestamp: Date(),
            kind: .collectRequest,
            outcome: .success,
            detail: "from=\(fromVPA)"
        ))

        return receipt
    }
}
