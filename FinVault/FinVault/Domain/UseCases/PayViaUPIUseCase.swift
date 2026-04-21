import Foundation

protocol PayViaUPIUseCasing: Sendable {
    func resolveVPA(_ vpa: String) async throws -> String?
    func execute(prefill: UPIPrefill, amount: Money, note: String?, sourceAccountID: UUID) async throws -> PaymentReceipt
}

struct PayViaUPIUseCase: PayViaUPIUseCasing {
    let paymentsRepository: any PaymentsRepositorying
    let accountsRepository: any AccountsRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let appAttestService: any AppAttestServicing
    let auditLog: any AuditLogRepositorying

    func resolveVPA(_ vpa: String) async throws -> String? {
        try await paymentsRepository.resolveVPA(vpa)
    }

    func execute(prefill: UPIPrefill, amount: Money, note: String?, sourceAccountID: UUID) async throws -> PaymentReceipt {
        guard amount > Money(amount: 0) else {
            throw VaultError.validation(.amountNonPositive)
        }

        let accounts = try await accountsRepository.fetchAccounts()
        guard let source = accounts.first(where: { $0.id == sourceAccountID }) else {
            throw VaultError.payment(.insufficientBalance)
        }
        guard source.balance >= amount else {
            throw VaultError.payment(.insufficientBalance)
        }

        do {
            try await biometricAuthenticator.authenticate(reason: "Authenticate to pay \(amount.formatted())")
        } catch {
            throw VaultError.payment(.reauthRequired)
        }

        _ = try? await appAttestService.assertion(for: Data(prefill.vpa.utf8))

        let receipt = try await paymentsRepository.payViaUPI(
            intent: prefill,
            amount: amount,
            note: note,
            sourceAccountID: sourceAccountID
        )

        try await auditLog.append(AuditEvent(
            id: UUID(),
            timestamp: Date(),
            kind: .upiPayment,
            outcome: .success,
            detail: "vpa=\(prefill.vpa) amount=***"
        ))

        return receipt
    }
}
