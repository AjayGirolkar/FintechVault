import SwiftUI

struct TransferContainerView: View {
    @Bindable var coordinator: TransferCoordinator

    var body: some View {
        NavigationStack(path: $coordinator.path) {
            TransferFormView(viewModel: coordinator.formViewModel)
                .navigationDestination(for: TransferRoute.self) { route in
                    destination(for: route)
                }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Cancel") { coordinator.finish() }
                            .accessibilityIdentifier("transfer.cancel")
                    }
                }
        }
    }

    @ViewBuilder
    private func destination(for route: TransferRoute) -> some View {
        switch route {
        case .form:
            TransferFormView(viewModel: coordinator.formViewModel)
        case .otp:
            if let viewModel = coordinator.otpViewModel {
                TransferOTPView(viewModel: viewModel)
            }
        case .confirm:
            if let viewModel = coordinator.confirmViewModel {
                TransferConfirmView(viewModel: viewModel)
            }
        case .success(let receipt):
            TransferSuccessView(receipt: receipt) { coordinator.finish() }
        }
    }
}

#if DEBUG
#Preview {
    TransferContainerView(coordinator: TransferCoordinator(
        container: AppContainer(launchArguments: []),
        onDismiss: {}
    ))
}
#endif
