import Observation
import Foundation

@Observable
@MainActor
final class TransferCoordinator {
    var path: [TransferRoute] = []
    let onDismiss: () -> Void
    let container: AppContainer

    let formViewModel: TransferFormViewModel
    private(set) var otpViewModel: TransferOTPViewModel?
    private(set) var confirmViewModel: TransferConfirmViewModel?

    init(container: AppContainer, onDismiss: @escaping () -> Void) {
        self.container = container
        self.onDismiss = onDismiss
        self.formViewModel = TransferFormViewModel(
            loadDashboard: container.makeLoadDashboardUseCase()
        )
        formViewModel.onNext = { [weak self] in self?.goToOTP() }
    }

    private func goToOTP() {
        guard let request = formViewModel.builtRequest() else { return }
        let viewModel = TransferOTPViewModel(otp: container.makeOTPUseCase())
        viewModel.onVerified = { [weak self] in self?.goToConfirm(request: request) }
        self.otpViewModel = viewModel
        path.append(.otp)
    }

    private func goToConfirm(request: TransferRequest) {
        let accounts = formViewModel.accounts
        let viewModel = TransferConfirmViewModel(
            request: request,
            accounts: accounts,
            submit: container.makeSubmitTransferUseCase()
        )
        viewModel.onSucceeded = { [weak self] receipt in self?.goToSuccess(receipt: receipt) }
        self.confirmViewModel = viewModel
        path.append(.confirm)
    }

    private func goToSuccess(receipt: TransferReceipt) {
        path.append(.success(receipt))
    }

    func finish() { onDismiss() }
}
