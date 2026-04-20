import Observation
import SwiftUI

@Observable
@MainActor
final class TransactionsTabCoordinator {
    enum Sheet: Identifiable, Hashable {
        case transfer
        var id: Self { self }
    }

    var sheet: Sheet?
    var transferCoordinator: TransferCoordinator?
    var lastEntryPoint: String?

    private let container: AppContainer
    var onTransferFinished: () -> Void

    init(container: AppContainer, onTransferFinished: @escaping () -> Void) {
        self.container = container
        self.onTransferFinished = onTransferFinished
    }

    func startBankTransfer() {
        lastEntryPoint = "Bank transfer"
        transferCoordinator = TransferCoordinator(container: container) { [weak self] in
            self?.sheet = nil
            self?.transferCoordinator = nil
            self?.onTransferFinished()
        }
        sheet = .transfer
    }

    func openFromHomeQuickAction(_ action: HomeTabViewModel.QuickAction) {
        switch action {
        case .bank:
            startBankTransfer()
        case .scanAndPay:
            lastEntryPoint = "Scan & pay"
        case .upiID:
            lastEntryPoint = "Send to UPI ID"
        case .contact:
            lastEntryPoint = "Pay a contact"
        case .recharge:
            lastEntryPoint = "Recharge"
        case .bills:
            lastEntryPoint = "Bills"
        case .travel:
            lastEntryPoint = "Travel"
        case .request:
            lastEntryPoint = "Request money"
        }
    }

    func openFromRecentPayee(_ payee: Beneficiary) {
        lastEntryPoint = "Pay \(payee.displayName)"
    }
}
