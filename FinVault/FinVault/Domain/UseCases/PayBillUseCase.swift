import Foundation

protocol FetchBillUseCasing: Sendable {
    func execute(billerID: UUID, consumerNumber: String) async throws -> BillFetchResult
}

protocol PayBillUseCasing: Sendable {
    func execute(billID: UUID, amount: Money, sourceAccountID: UUID) async throws -> PaymentReceipt
}

struct FetchBillUseCase: FetchBillUseCasing {
    let billersRepository: any BillersRepositorying

    func execute(billerID: UUID, consumerNumber: String) async throws -> BillFetchResult {
        do {
            return try await billersRepository.fetchBill(billerID: billerID, consumerNumber: consumerNumber)
        } catch {
            throw VaultError.bill(.fetchFailed)
        }
    }
}

struct PayBillUseCase: PayBillUseCasing {
    let paymentsRepository: any PaymentsRepositorying
    let accountsRepository: any AccountsRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let appAttestService: any AppAttestServicing
    let auditLog: any AuditLogRepositorying

    func execute(billID: UUID, amount: Money, sourceAccountID: UUID) async throws -> PaymentReceipt {
        let accounts = try await accountsRepository.fetchAccounts()
        guard let source = accounts.first(where: { $0.id == sourceAccountID }) else {
            throw VaultError.payment(.insufficientBalance)
        }
        guard source.balance >= amount else {
            throw VaultError.payment(.insufficientBalance)
        }

        do {
            try await biometricAuthenticator.authenticate(reason: "Authenticate to pay bill")
        } catch {
            throw VaultError.payment(.reauthRequired)
        }

        _ = try? await appAttestService.assertion(for: billID.uuidString.data(using: .utf8)!)

        let receipt = try await paymentsRepository.payBill(billID: billID, amount: amount, sourceAccountID: sourceAccountID)

        try await auditLog.append(AuditEvent(
            id: UUID(),
            timestamp: Date(),
            kind: .billPayment,
            outcome: .success,
            detail: "billID=\(billID) amount=***"
        ))

        return receipt
    }
}
