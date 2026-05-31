import Observation
import Foundation

@Observable
@MainActor
final class TransferFormViewModel {
    enum State: Equatable {
        case loading
        case ready
        case error(VaultError)
    }

    private(set) var state: State = .loading
    private(set) var accounts: [Account] = []

    var sourceID: UUID?
    var destinationID: UUID?
    var amountString: String = ""
    var memo: String = ""

    private(set) var validation: VaultError?
    var onNext: (() -> Void)?

    private let loadDashboard: any LoadDashboardUseCasing

    init(loadDashboard: any LoadDashboardUseCasing) {
        self.loadDashboard = loadDashboard
    }

    func onAppear() async {
        await reload()
    }

    func reload() async {
        state = .loading
        do {
            let snapshot = try await loadDashboard.execute()
            accounts = snapshot.accounts
            if sourceID == nil { sourceID = accounts.first?.id }
            if destinationID == nil, accounts.count > 1 { destinationID = accounts[1].id }
            state = .ready
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.validation(.unknown))
        }
    }

    var source: Account? { accounts.first { $0.id == sourceID } }
    var destination: Account? { accounts.first { $0.id == destinationID } }

    var canContinue: Bool {
        builtRequest() != nil
    }

    func builtRequest() -> TransferRequest? {
        guard let sourceID, let destinationID else { return nil }
        guard sourceID != destinationID else { return nil }
        let normalized = amountString
            .replacingOccurrences(of: ",", with: ".")
            .trimmingCharacters(in: .whitespaces)
        guard let decimal = Decimal(string: normalized), decimal > 0 else { return nil }
        if memo.count > 80 { return nil }
        let currency = source?.balance.currencyCode ?? "USD"
        return TransferRequest(
            sourceID: sourceID,
            destinationID: destinationID,
            amount: Money(amount: decimal, currencyCode: currency),
            memo: memo.isEmpty ? nil : memo
        )
    }

    func validateAndContinue() {
        guard let request = builtRequest() else {
            validation = .validation(.amountNonPositive)
            Haptics.warning()
            return
        }
        do {
            let useCase = SubmitTransferUseCase(
                accountsRepository: StubValidationAccounts(accounts: accounts),
                transactionsRepository: NoopTransactions(),
                auditLog: NoopAudit(),
                biometricAuthenticator: StubVaultBiometricAuthenticator(mode: .alwaysSucceed),
                appAttestService: StubAppAttestService()
            )
            try useCase.validate(request, accounts: accounts)
            validation = nil
            Haptics.tap()
            onNext?()
        } catch let error as VaultError {
            validation = error
            Haptics.warning()
        } catch {
            validation = .validation(.unknown)
        }
    }
}

private struct StubValidationAccounts: AccountsRepositorying {
    let accounts: [Account]
    func fetchAccounts() async throws -> [Account] { accounts }
    func balanceHistory(for accountID: UUID, days: Int) async throws -> [BalancePoint] { [] }
    func netWorthHistory(days: Int) async throws -> [BalancePoint] { [] }
    func applyTransfer(from sourceID: UUID, to destinationID: UUID, amount: Money) async throws {}
}

private struct NoopTransactions: TransactionsRepositorying {
    func transactions(for accountID: UUID, limit: Int) async throws -> [Transaction] { [] }
    func append(_ transaction: Transaction) async throws {}
}

private struct NoopAudit: AuditLogRepositorying {
    func append(_ event: AuditEvent) async throws {}
    func recent(limit: Int) async throws -> [AuditEvent] { [] }
}
