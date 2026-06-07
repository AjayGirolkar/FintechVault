import SwiftUI

struct PrivacyDataView: View {
    @Bindable var viewModel: PrivacyDataViewModel

    var body: some View {
        List {
            exportSection
            dangerSection
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Privacy & Data")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            "Delete Account",
            isPresented: Binding(
                get: { if case .confirming = viewModel.deleteState { return true }; return false },
                set: { if !$0 { viewModel.cancelDelete() } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete Account", role: .destructive) {
                Task { await viewModel.confirmDelete() }
            }
            Button("Cancel", role: .cancel) { viewModel.cancelDelete() }
        } message: {
            if viewModel.blockingDues.isEmpty {
                Text("This will permanently delete all your data. This action cannot be undone.")
            } else {
                Text("Outstanding dues must be cleared before deleting:\n\(viewModel.blockingDues.joined(separator: "\n"))")
            }
        }
        .alert("Error", isPresented: Binding(
            get: {
                if case .failed = viewModel.deleteState { return true }
                if case .failed = viewModel.exportState { return true }
                return false
            },
            set: { if !$0 {
                viewModel.dismissDeleteError()
                viewModel.dismissExportResult()
            }}
        )) {
            Button("OK") {
                viewModel.dismissDeleteError()
                viewModel.dismissExportResult()
            }
        } message: {
            if case .failed(let e) = viewModel.deleteState {
                Text(e.errorDescription ?? "An error occurred.")
            } else if case .failed(let e) = viewModel.exportState {
                Text(e.errorDescription ?? "An error occurred.")
            }
        }
        .overlay(alignment: .bottom) {
            if case .exported(let jobID) = viewModel.exportState {
                exportedBanner(jobID: jobID)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                            viewModel.dismissExportResult()
                        }
                    }
            }
        }
        .animation(.easeInOut(duration: 0.3), value: exportAnimationValue)
        .accessibilityIdentifier("settings.privacy")
    }

    private var exportSection: some View {
        Section {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Request Data Export")
                        .fontWeight(.medium)
                    Text("We'll prepare a copy of your data. You'll receive a reference ID.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if case .exporting = viewModel.exportState {
                    ProgressView().controlSize(.small)
                } else {
                    Button("Export") { Task { await viewModel.requestExport() } }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                }
            }
            .padding(.vertical, 4)
        } header: {
            Text("Your Data")
        }
    }

    private var dangerSection: some View {
        Section {
            Button(role: .destructive) {
                Task { await viewModel.initiateDelete() }
            } label: {
                HStack {
                    if case .deleting = viewModel.deleteState {
                        ProgressView().controlSize(.small)
                            .padding(.trailing, 4)
                    }
                    Text("Delete Account")
                        .fontWeight(.medium)
                }
            }
            .disabled({
                if case .deleting = viewModel.deleteState { return true }
                return false
            }())
        } header: {
            Text("Danger Zone")
        } footer: {
            Text("Deleting your account is permanent and cannot be undone. Outstanding dues must be cleared first.")
        }
    }

    private func exportedBanner(jobID: String) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(FinColors.gain)
                Text("Export requested")
                    .fontWeight(.medium)
            }
            Text("Reference: \(jobID)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.bottom, 24)
    }

    private var exportAnimationValue: Bool {
        if case .exported = viewModel.exportState { return true }
        return false
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        PrivacyDataView(viewModel: PrivacyDataViewModel(
            exportUseCase: AppContainer(launchArguments: []).makeExportDataUseCase(),
            deleteUseCase: AppContainer(launchArguments: []).makeDeleteAccountUseCase(),
            onAccountDeleted: {}
        ))
    }
    .environment(UserPreferences())
}
#endif
