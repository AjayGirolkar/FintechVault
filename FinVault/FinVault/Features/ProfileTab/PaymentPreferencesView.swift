import SwiftUI

struct PaymentPreferencesView: View {
    @Bindable var viewModel: PaymentPreferencesViewModel

    var body: some View {
        content
            .navigationTitle("Payment Preferences")
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    if case .saving = viewModel.state {
                        ProgressView().controlSize(.small)
                    } else {
                        Button("Save") { Task { await viewModel.save() } }
                            .fontWeight(.semibold)
                            .disabled(isSaveDisabled)
                    }
                }
            }
            .alert("Error", isPresented: Binding(
                get: { viewModel.errorAlert != nil },
                set: { if !$0 { viewModel.errorAlert = nil } }
            )) {
                Button("OK") { viewModel.errorAlert = nil }
            } message: {
                Text(viewModel.errorAlert?.errorDescription ?? "An error occurred.")
            }
            .overlay(alignment: .bottom) {
                if viewModel.isSaved {
                    savedBanner
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .onAppear {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                                viewModel.isSaved = false
                            }
                        }
                }
            }
            .animation(.easeInOut(duration: 0.3), value: viewModel.isSaved)
            .accessibilityIdentifier("settings.payments")
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView()
        case .error(let error):
            ErrorView(error: error, retry: { Task { await viewModel.onAppear() } })
        case .loaded, .saving:
            form
        }
    }

    private var form: some View {
        Form {
            Section {
                LabeledContent("UPI ID") {
                    TextField("e.g. name@bank", text: $viewModel.defaultUPIID)
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.emailAddress)
                        .autocapitalization(.none)
                }
            } header: {
                Text("Default UPI")
            } footer: {
                Text("Used as the default sender VPA for UPI payments.")
            }

            Section {
                amountField(
                    label: "Per Transaction",
                    text: $viewModel.perTransactionLimitText,
                    placeholder: "100000"
                )
                amountField(
                    label: "Daily Limit",
                    text: $viewModel.dailyLimitText,
                    placeholder: "200000"
                )
                amountField(
                    label: "OTP Threshold",
                    text: $viewModel.otpThresholdText,
                    placeholder: "10000"
                )
            } header: {
                Text("Transaction Limits (₹)")
            } footer: {
                Text("Transactions above the OTP threshold require additional verification.")
            }
        }
    }

    private func amountField(label: String, text: Binding<String>, placeholder: String) -> some View {
        LabeledContent(label) {
            TextField(placeholder, text: text)
                .multilineTextAlignment(.trailing)
                .keyboardType(.numberPad)
        }
    }

    private var isSaveDisabled: Bool {
        if case .saving = viewModel.state { return true }
        return false
    }

    private var savedBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(FinColors.gain)
            Text("Preferences saved")
                .fontWeight(.medium)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.thinMaterial, in: Capsule())
        .padding(.bottom, 24)
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        PaymentPreferencesView(viewModel: PaymentPreferencesViewModel(
            loadUseCase: AppContainer(launchArguments: []).makeLoadProfileUseCase(),
            updateUseCase: AppContainer(launchArguments: []).makeUpdatePaymentPreferencesUseCase()
        ))
    }
    .environment(UserPreferences())
}
#endif
