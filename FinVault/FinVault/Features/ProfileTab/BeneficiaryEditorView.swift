import SwiftUI

struct BeneficiaryEditorView: View {
    @Bindable var viewModel: BeneficiaryEditorViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section("Name") {
                TextField("Full name", text: $viewModel.displayName)
                    .autocorrectionDisabled()
            }

            Section {
                TextField("UPI ID (e.g. name@upi)", text: $viewModel.vpa)
                    .keyboardType(.emailAddress)
                    .autocorrectionDisabled()
                    .autocapitalization(.none)
            } header: {
                Text("UPI / VPA")
            } footer: {
                Text("Required for UPI transfers.")
            }

            Section("Bank Details (optional)") {
                TextField("Bank name", text: $viewModel.bankName)
                    .autocorrectionDisabled()
                TextField("IFSC code", text: $viewModel.ifsc)
                    .autocorrectionDisabled()
                    .autocapitalization(.allCharacters)
            }
        }
        .navigationTitle(viewModel.isNew ? "Add Beneficiary" : "Edit Beneficiary")
        .navigationBarTitleDisplayMode(.inline)
        .task { await viewModel.onAppear() }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                if viewModel.isSaving {
                    ProgressView()
                } else {
                    Button("Save") { Task { await viewModel.save() } }
                        .fontWeight(.semibold)
                        .disabled(!viewModel.canSave)
                }
            }
        }
        .onChange(of: viewModel.didSave) { _, saved in
            if saved { dismiss() }
        }
        .alert("Error", isPresented: Binding(
            get: { viewModel.errorAlert != nil },
            set: { if !$0 { viewModel.errorAlert = nil } }
        )) {
            Button("OK") { viewModel.errorAlert = nil }
        } message: {
            Text(viewModel.errorAlert?.errorDescription ?? "An error occurred.")
        }
        .accessibilityIdentifier("beneficiary.editor.form")
    }
}

#if DEBUG
#Preview("New Beneficiary") {
    NavigationStack {
        BeneficiaryEditorView(viewModel: BeneficiaryEditorViewModel(
            beneficiaryID: nil,
            useCase: AppContainer(launchArguments: []).makeManageBeneficiariesUseCase()
        ))
    }
    .environment(UserPreferences())
}
#endif
