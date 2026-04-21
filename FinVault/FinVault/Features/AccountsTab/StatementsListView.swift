import SwiftUI

struct StatementsListView: View {
    @Bindable var viewModel: StatementsListViewModel

    var body: some View {
        content
            .navigationTitle("Statements")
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
                title: "No statements",
                message: "Statements will appear here after your first billing cycle.",
                systemImage: "doc.text"
            )
        case .loaded(let statements):
            List(statements) { statement in
                Button { viewModel.selectStatement(statement) } label: {
                    StatementRow(statement: statement)
                }
                .buttonStyle(.plain)
            }
            .listStyle(.insetGrouped)
        }
    }
}

private struct StatementRow: View {
    let statement: Statement

    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.accentColor.opacity(0.12))
                .frame(width: 38, height: 38)
                .overlay(
                    Image(systemName: "doc.text.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.tint)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(periodLabel)
                    .font(.subheadline.weight(.semibold))
                Text(statement.ownerName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(statement.closingBalance.formatted(locale: .init(identifier: "en_IN")))
                    .font(.subheadline.weight(.medium))
                    .monospacedDigit()
                if !statement.isPDFAvailable {
                    Text("PDF pending")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private var periodLabel: String {
        let fmt = Date.FormatStyle().month(.abbreviated).year()
        return "\(statement.periodStart.formatted(fmt)) – \(statement.periodEnd.formatted(fmt))"
    }
}
