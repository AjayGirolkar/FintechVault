import SwiftUI

struct MandateDetailView: View {
    @Bindable var viewModel: MandateDetailViewModel

    var body: some View {
        content
            .navigationTitle("Mandate Detail")
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
            .alert("Error", isPresented: Binding(
                get: { viewModel.revokeError != nil },
                set: { if !$0 { viewModel.revokeError = nil } }
            )) {
                Button("OK", role: .cancel) { viewModel.revokeError = nil }
            } message: {
                Text(viewModel.revokeError?.errorDescription ?? "Something went wrong.")
            }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView()
        case .error(let error):
            ErrorView(error: error) { Task { await viewModel.reload() } }
        case .loaded(let mandate):
            loaded(mandate)
        }
    }

    private func loaded(_ mandate: AutopayMandate) -> some View {
        List {
            Section {
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.accentColor.opacity(0.14))
                        .frame(width: 48, height: 48)
                        .overlay(
                            Image(systemName: mandate.billerIcon)
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(.tint)
                        )
                    VStack(alignment: .leading, spacing: 4) {
                        Text(mandate.billerName)
                            .font(.headline)
                        StatusBadge(status: mandate.status)
                    }
                }
                .padding(.vertical, 4)
            }

            Section("Details") {
                LabeledRow(
                    label: "Max amount",
                    value: mandate.maxAmount.formatted(locale: .init(identifier: "en_IN"))
                )
                LabeledRow(label: "Frequency", value: mandate.frequency.displayName)
                LabeledRow(
                    label: "Started",
                    value: mandate.startDate.formatted(date: .abbreviated, time: .omitted)
                )
                if let end = mandate.endDate {
                    LabeledRow(label: "Ends", value: end.formatted(date: .abbreviated, time: .omitted))
                } else {
                    LabeledRow(label: "Ends", value: "No end date")
                }
                LabeledRow(
                    label: "Created",
                    value: mandate.createdAt.formatted(date: .abbreviated, time: .omitted)
                )
            }

            if mandate.status == .active {
                Section {
                    Button(role: .destructive) {
                        Task { await viewModel.revokeMandate() }
                    } label: {
                        HStack {
                            if viewModel.isRevoking {
                                ProgressView().frame(width: 20)
                            } else {
                                Image(systemName: "xmark.circle.fill")
                            }
                            Text("Revoke autopay")
                        }
                        .foregroundStyle(.red)
                    }
                    .disabled(viewModel.isRevoking)
                    .accessibilityLabel("Revoke autopay mandate. Biometric authentication required.")
                } footer: {
                    Text("Revoking requires Face ID. FinVault will stop debiting payments for this mandate.")
                        .font(.caption)
                }
            }
        }
        .listStyle(.insetGrouped)
    }
}

private struct LabeledRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.subheadline.weight(.medium))
        }
    }
}

private struct StatusBadge: View {
    let status: AutopayMandate.Status

    var body: some View {
        Text(status == .active ? "Active" : "Revoked")
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                Capsule().fill(status == .active
                               ? Color.green.opacity(0.14)
                               : Color(.tertiarySystemBackground))
            )
            .foregroundStyle(status == .active ? Color.green : Color.secondary)
    }
}
