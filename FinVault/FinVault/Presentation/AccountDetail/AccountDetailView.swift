import SwiftUI
import Charts

struct AccountDetailView: View {
    @Bindable var viewModel: AccountDetailViewModel

    var body: some View {
        content
            .navigationTitle("Account")
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
            .refreshable { await viewModel.reload() }
            .accessibilityIdentifier("accountDetail.view")
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView()
        case .error(let error):
            ErrorView(error: error) { Task { await viewModel.reload() } }
        case .loaded(let detail):
            loaded(detail)
        }
    }

    @ViewBuilder private func loaded(_ detail: AccountDetail) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                header(detail.account)
                chart(detail.history)
                transactions(detail.transactions)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
    }

    private func header(_ account: Account) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(account.displayName)
                .font(.title3.weight(.semibold))
            Text("Account ••\(account.accountNumberSuffix)")
                .font(.footnote).foregroundStyle(.secondary)
            Text(account.balance.formatted())
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .padding(.top, 4)
                .accessibilityIdentifier("accountDetail.balance")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func chart(_ points: [BalancePoint]) -> some View {
        Chart(points, id: \.date) { point in
            LineMark(
                x: .value("Date", point.date),
                y: .value("Balance", NSDecimalNumber(decimal: point.balance.amount).doubleValue)
            )
            .foregroundStyle(Color.accentColor)
            .interpolationMethod(.catmullRom)

            AreaMark(
                x: .value("Date", point.date),
                y: .value("Balance", NSDecimalNumber(decimal: point.balance.amount).doubleValue)
            )
            .foregroundStyle(
                LinearGradient(
                    colors: [Color.accentColor.opacity(0.3), Color.accentColor.opacity(0.02)],
                    startPoint: .top, endPoint: .bottom
                )
            )
            .interpolationMethod(.catmullRom)
        }
        .chartYAxis {
            AxisMarks(position: .leading) { _ in
                AxisGridLine().foregroundStyle(.secondary.opacity(0.25))
                AxisValueLabel().foregroundStyle(.secondary)
            }
        }
        .frame(height: 180)
    }

    private func transactions(_ items: [Transaction]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Recent activity", trailing: "\(items.count)")
            if items.isEmpty {
                EmptyStateView(title: "No recent activity")
            } else {
                VStack(spacing: 0) {
                    ForEach(items) { txn in
                        TransactionRow(transaction: txn)
                        if txn.id != items.last?.id {
                            Divider().padding(.leading, 52)
                        }
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(.secondarySystemBackground))
                )
            }
        }
    }
}

private struct TransactionRow: View {
    let transaction: Transaction

    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(color.opacity(0.18))
                .frame(width: 36, height: 36)
                .overlay(
                    Image(systemName: transaction.direction == .credit ? "arrow.down.left" : "arrow.up.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(color)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.merchant).font(.body.weight(.medium))
                if let memo = transaction.memo {
                    Text(memo).font(.caption).foregroundStyle(.secondary)
                } else {
                    Text(transaction.date, format: .dateTime.month().day())
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(formattedAmount)
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(color)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private var color: Color {
        transaction.direction == .credit ? .green : .primary
    }

    private var formattedAmount: String {
        let sign = transaction.direction == .credit ? "+" : "−"
        return "\(sign)\(transaction.amount.formatted())"
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        AccountDetailView(viewModel: AccountDetailViewModel(
            accountID: DemoSeed.checkingID,
            useCase: PreviewLoadAccountDetailUseCase()
        ))
    }
}
#endif
