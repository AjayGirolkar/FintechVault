import Foundation

struct TransferRequest: Sendable, Equatable {
    let sourceID: UUID
    let destinationID: UUID
    let amount: Money
    let memo: String?
}

struct TransferReceipt: Sendable, Equatable {
    let transactionID: UUID
    let submittedAt: Date
    let request: TransferRequest
}

protocol SubmitTransferUseCasing: Sendable {
    func validate(_ request: TransferRequest, accounts: [Account]) throws
    func execute(_ request: TransferRequest) async throws -> TransferReceipt
}

struct SubmitTransferUseCase: SubmitTransferUseCasing {
    let accountsRepository: any AccountsRepositorying
    let transactionsRepository: any TransactionsRepositorying
    let auditLog: any AuditLogRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let appAttestService: any AppAttestServicing

    func validate(_ request: TransferRequest, accounts: [Account]) throws {
        guard request.sourceID != request.destinationID else {
            throw VaultError.validation(.sameSourceAndDestination)
        }
        guard request.amount.amount > 0 else {
            throw VaultError.validation(.amountNonPositive)
        }
        if let memo = request.memo, memo.count > 80 {
            throw VaultError.validation(.memoTooLong)
        }
        guard let source = accounts.first(where: { $0.id == request.sourceID }) else {
            throw VaultError.validation(.unknown)
        }
        guard accounts.contains(where: { $0.id == request.destinationID }) else {
            throw VaultError.validation(.unknown)
        }
        guard source.balance.amount >= request.amount.amount else {
            throw VaultError.validation(.amountExceedsBalance)
        }
    }

    func execute(_ request: TransferRequest) async throws -> TransferReceipt {
        do {
            try await biometricAuthenticator.authenticate(reason: "Authorize this transfer")
        } catch {
            try? await auditLog.append(.init(
                id: UUID(), timestamp: Date(),
                kind: .transferFailed, outcome: .failure,
                detail: "Re-auth denied"
            ))
            throw VaultError.transfer(.reauthRequired)
        }

        let payload = try JSONEncoder().encode(TransferAssertionPayload(request: request))
        _ = try? await appAttestService.assertion(for: payload)

        let accounts = try await accountsRepository.fetchAccounts()
        try validate(request, accounts: accounts)

        do {
            try await accountsRepository.applyTransfer(
                from: request.sourceID,
                to: request.destinationID,
                amount: request.amount
            )
        } catch {
            try? await auditLog.append(.init(
                id: UUID(), timestamp: Date(),
                kind: .transferFailed, outcome: .failure,
                detail: "applyTransfer threw"
            ))
            throw VaultError.transfer(.persistFailed)
        }

        let txn = Transaction(
            id: UUID(),
            accountID: request.sourceID,
            date: Date(),
            merchant: "Internal transfer",
            memo: request.memo,
            amount: request.amount,
            direction: .debit
        )
        try await transactionsRepository.append(txn)

        let receipt = TransferReceipt(
            transactionID: txn.id,
            submittedAt: txn.date,
            request: request
        )

        try await auditLog.append(.init(
            id: UUID(), timestamp: Date(),
            kind: .transferSucceeded, outcome: .success,
            detail: "txn: \(txn.id.uuidString.prefix(8))"
        ))
        return receipt
    }
}

private struct TransferAssertionPayload: Encodable {
    let source: String
    let destination: String
    let amount: String
    let nonce: String

    init(request: TransferRequest) {
        self.source = request.sourceID.uuidString
        self.destination = request.destinationID.uuidString
        self.amount = "\(request.amount.amount)"
        self.nonce = UUID().uuidString
    }
}
