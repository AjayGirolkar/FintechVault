import SwiftUI

struct TransferFormView: View {
    @Bindable var viewModel: TransferFormViewModel

    var body: some View {
        content
            .navigationTitle("New Transfer")
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
            .accessibilityIdentifier("transfer.form.view")
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView()
        case .error(let error):
            ErrorView(error: error) { Task { await viewModel.reload() } }
        case .ready:
            form
        }
    }

    private var form: some View {
        Form {
            Section("From") {
                accountPicker(selection: $viewModel.sourceID, accessibilityID: "transfer.form.source")
            }
            Section("To") {
                accountPicker(selection: $viewModel.destinationID, accessibilityID: "transfer.form.destination")
            }
            Section("Amount") {
                TextField("0.00", text: $viewModel.amountString)
                    .keyboardType(.decimalPad)
                    .font(.system(.title2, design: .rounded, weight: .semibold))
                    .monospacedDigit()
                    .accessibilityIdentifier("transfer.form.amount")
            }
            Section("Memo (optional)") {
                TextField("What's this for?", text: $viewModel.memo, axis: .vertical)
                    .lineLimit(1...3)
                    .accessibilityIdentifier("transfer.form.memo")
            }
            if let validation = viewModel.validation {
                Section {
                    Text(validation.errorDescription ?? "")
                        .font(.footnote)
                        .foregroundStyle(FinColors.loss)
                        .accessibilityIdentifier("transfer.form.validation")
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button(action: viewModel.validateAndContinue) {
                Text("Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(!viewModel.canContinue)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .accessibilityIdentifier("transfer.form.continue")
        }
    }

    @ViewBuilder
    private func accountPicker(selection: Binding<UUID?>, accessibilityID: String) -> some View {
        Picker("Account", selection: selection) {
            ForEach(viewModel.accounts) { account in
                VStack(alignment: .leading) {
                    Text(account.displayName)
                    Text("••\(account.accountNumberSuffix) · \(account.balance.formatted())")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .tag(Optional(account.id))
            }
        }
        .accessibilityIdentifier(accessibilityID)
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        TransferFormView(viewModel: TransferFormViewModel(
            loadDashboard: PreviewLoadDashboardUseCase()
        ))
    }
}
#endif
