import SwiftUI

struct AddressEditorView: View {
    @Bindable var viewModel: AddressEditorViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section("Label") {
                TextField("e.g. Home, Office", text: $viewModel.label)
                    .autocorrectionDisabled()
            }

            Section("Address") {
                TextField("Street / Building", text: $viewModel.line1)
                TextField("Area / Locality (optional)", text: $viewModel.line2)
                TextField("City", text: $viewModel.city)
                TextField("State", text: $viewModel.stateField)
                TextField("Pincode", text: $viewModel.pincode)
                    .keyboardType(.numberPad)
            }
        }
        .navigationTitle(viewModel.isNew ? "Add Address" : "Edit Address")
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
        .accessibilityIdentifier("address.editor.form")
    }
}

#if DEBUG
#Preview("New Address") {
    NavigationStack {
        AddressEditorView(viewModel: AddressEditorViewModel(
            addressID: nil,
            loadUseCase: AppContainer(launchArguments: []).makeLoadProfileUseCase(),
            upsertUseCase: AppContainer(launchArguments: []).makeUpsertAddressUseCase()
        ))
    }
    .environment(UserPreferences())
}
#endif
