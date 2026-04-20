import SwiftUI

struct TransactionsTabView: View {
    @Bindable var coordinator: TransactionsTabCoordinator

    var body: some View {
        NavigationStack {
            List {
                if let entry = coordinator.lastEntryPoint {
                    Section {
                        Text("Opened from Home: \(entry)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Section {
                    Button {
                        coordinator.startBankTransfer()
                    } label: {
                        Label("New bank transfer", systemImage: "arrow.left.arrow.right")
                    }
                    .accessibilityIdentifier("transactions.newTransfer")
                } footer: {
                    Text("Other payment rails (UPI, QR, bills, recharge, travel) are stubbed in this phase.")
                }

                Section("Coming soon") {
                    Label("Scan & pay", systemImage: "qrcode.viewfinder")
                    Label("UPI ID", systemImage: "at")
                    Label("Recharge", systemImage: "bolt.fill")
                    Label("Bills", systemImage: "doc.text")
                    Label("Travel", systemImage: "airplane")
                }
            }
            .navigationTitle("Transactions")
            .navigationBarTitleDisplayMode(.inline)
        }
        .sheet(item: $coordinator.sheet) { sheet in
            switch sheet {
            case .transfer:
                if let transferCoordinator = coordinator.transferCoordinator {
                    TransferContainerView(coordinator: transferCoordinator)
                        .interactiveDismissDisabled()
                }
            }
        }
        .accessibilityIdentifier("transactions.view")
    }
}

#if DEBUG
#Preview {
    TransactionsTabView(coordinator: TransactionsTabCoordinator(container: AppContainer(launchArguments: []), onTransferFinished: {}))
}
#endif
