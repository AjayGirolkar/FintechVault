import SwiftUI

struct ConfirmDeleteAccountView: View {
    @Bindable var viewModel: ConfirmDeleteAccountViewModel

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Delete Account")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Cancel") { viewModel.dismiss() }
                    }
                }
                .task { await viewModel.onAppear() }
                .alert("Error", isPresented: Binding(
                    get: { if case .failed = viewModel.state { return true }; return false },
                    set: { if !$0 { viewModel.dismissError() } }
                )) {
                    Button("OK") { viewModel.dismissError() }
                } message: {
                    if case .failed(let e) = viewModel.state {
                        Text(e.errorDescription ?? "An error occurred.")
                    }
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loadingDues:
            LoadingView()
        case .idle:
            deleteConfirmationBody(blockingDues: [])
        case .ready(let blockingDues):
            deleteConfirmationBody(blockingDues: blockingDues)
        case .deleting:
            VStack(spacing: 20) {
                ProgressView()
                Text("Deleting your account…")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed:
            deleteConfirmationBody(blockingDues: [])
        }
    }

    private func deleteConfirmationBody(blockingDues: [String]) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 24) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(FinColors.loss)
                        .padding(.top, 32)

                    VStack(spacing: 8) {
                        Text("This action is permanent")
                            .font(.title3.bold())
                        Text("Deleting your account will permanently erase all your data, transaction history, and saved preferences. This cannot be undone.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    if !blockingDues.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("Outstanding Dues", systemImage: "exclamationmark.circle.fill")
                                .font(.subheadline.bold())
                                .foregroundStyle(FinColors.warning)

                            ForEach(blockingDues, id: \.self) { due in
                                HStack(spacing: 8) {
                                    Image(systemName: "circle.fill")
                                        .font(.system(size: 5))
                                        .foregroundStyle(.secondary)
                                    Text(due)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }

                            Text("Clear all dues before deleting your account.")
                                .font(.caption)
                                .foregroundStyle(FinColors.warning)
                        }
                        .padding()
                        .background(FinColors.warning.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
                .padding(.horizontal, 24)
            }

            VStack(spacing: 12) {
                Button(role: .destructive) {
                    Task { await viewModel.confirmDelete() }
                } label: {
                    Text("Delete My Account")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(FinColors.loss, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .foregroundStyle(.white)
                }
                .disabled(!blockingDues.isEmpty)

                Button("Cancel") { viewModel.dismiss() }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
            .padding(.top, 16)
        }
    }
}
