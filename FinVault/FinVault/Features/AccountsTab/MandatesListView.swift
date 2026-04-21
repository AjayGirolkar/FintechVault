import SwiftUI

struct MandatesListView: View {
    @Bindable var viewModel: MandatesListViewModel

    var body: some View {
        content
            .navigationTitle("Autopay Mandates")
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
            .refreshable { await viewModel.reload() }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView()
        case .error(let error):
            ErrorView(error: error) { Task { await viewModel.reload() } }
        case .empty:
            EmptyStateView(
                title: "No autopay mandates",
                message: "Set up autopay on a saved bill to automate payments.",
                systemImage: "repeat.circle"
            )
        case .loaded(let mandates):
            let active = mandates.filter { $0.status == .active }
            let revoked = mandates.filter { $0.status == .revoked }

            List {
                if !active.isEmpty {
                    Section {
                        ForEach(active) { mandate in
                            Button { viewModel.selectMandate(mandate.id) } label: {
                                MandateRow(mandate: mandate)
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        SectionHeader(title: "Active", trailing: "\(active.count)")
                    }
                }

                if !revoked.isEmpty {
                    Section {
                        ForEach(revoked) { mandate in
                            Button { viewModel.selectMandate(mandate.id) } label: {
                                MandateRow(mandate: mandate)
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        SectionHeader(title: "Revoked", trailing: nil)
                    }
                }
            }
            .listStyle(.insetGrouped)
        }
    }
}

private struct MandateRow: View {
    let mandate: AutopayMandate

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(mandate.status == .active
                      ? Color.accentColor.opacity(0.14)
                      : Color(.tertiarySystemBackground))
                .frame(width: 38, height: 38)
                .overlay(
                    Image(systemName: mandate.billerIcon)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(mandate.status == .active ? Color.accentColor : .secondary)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(mandate.billerName)
                    .font(.subheadline.weight(.semibold))
                Text("Up to \(mandate.maxAmount.formatted(locale: .init(identifier: "en_IN"))) · \(mandate.frequency.displayName)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            StatusBadge(status: mandate.status)
        }
        .padding(.vertical, 2)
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
