import SwiftUI
import Charts

struct DashboardView: View {
    @Bindable var viewModel: DashboardViewModel

    var body: some View {
        content
            .navigationTitle("FinVault")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: viewModel.openSettings) {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityIdentifier("dashboard.settings")
                }
            }
            .task { await viewModel.onAppear() }
            .refreshable { await viewModel.reload() }
            .accessibilityIdentifier("dashboard.view")
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView(message: "Loading your accounts…")
        case .error(let error):
            ErrorView(error: error) {
                Task { await viewModel.reload() }
            }
        case .loaded(let snapshot):
            loaded(snapshot)
        }
    }

    @ViewBuilder private func loaded(_ snapshot: DashboardSnapshot) -> some View {
        ScrollView {
            VStack(spacing: 24) {
                netWorthCard(snapshot)
                accountsList(snapshot)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .safeAreaInset(edge: .bottom) {
            Button(action: viewModel.openTransfer) {
                Label("Transfer", systemImage: "arrow.left.arrow.right")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .accessibilityIdentifier("dashboard.transfer")
        }
    }

    private func netWorthCard(_ snapshot: DashboardSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Net worth")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text(snapshot.netWorth.formatted())
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .accessibilityIdentifier("dashboard.netWorth")

            if !snapshot.netWorthTrend.isEmpty {
                Chart(snapshot.netWorthTrend, id: \.date) { point in
                    AreaMark(
                        x: .value("Date", point.date),
                        y: .value("Balance", NSDecimalNumber(decimal: point.balance.amount).doubleValue)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color.accentColor.opacity(0.35), Color.accentColor.opacity(0.02)],
                            startPoint: .top, endPoint: .bottom
                        )
                    )
                    .interpolationMethod(.catmullRom)

                    LineMark(
                        x: .value("Date", point.date),
                        y: .value("Balance", NSDecimalNumber(decimal: point.balance.amount).doubleValue)
                    )
                    .foregroundStyle(Color.accentColor)
                    .interpolationMethod(.catmullRom)
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .frame(height: 140)
                .accessibilityIdentifier("dashboard.chart")
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
    }

    private func accountsList(_ snapshot: DashboardSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Accounts", trailing: "\(snapshot.accounts.count)")
            VStack(spacing: 10) {
                ForEach(snapshot.accounts) { account in
                    Button {
                        viewModel.selectAccount(account.id)
                    } label: {
                        AccountRow(account: account)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("dashboard.account.\(account.accountNumberSuffix)")
                }
            }
        }
    }
}

private struct AccountRow: View {
    let account: Account

    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.accentColor.opacity(0.15))
                .frame(width: 40, height: 40)
                .overlay(
                    Image(systemName: symbol)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.tint)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(account.displayName).font(.body.weight(.semibold))
                Text("••\(account.accountNumberSuffix)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(account.balance.formatted())
                .font(.body.weight(.semibold))
                .monospacedDigit()
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
    }

    private var symbol: String {
        switch account.kind {
        case .checking:   return "banknote"
        case .savings:    return "building.columns"
        case .investment: return "chart.line.uptrend.xyaxis"
        }
    }
}

#if DEBUG
#Preview("Loaded") {
    NavigationStack {
        DashboardView(viewModel: DashboardViewModel(
            useCase: PreviewLoadDashboardUseCase(),
            onSelectAccount: { _ in },
            onOpenTransfer: {},
            onOpenSettings: {}
        ))
    }
}

#Preview("Error") {
    NavigationStack {
        DashboardView(viewModel: DashboardViewModel(
            useCase: PreviewLoadDashboardUseCase(error: .network(.offline)),
            onSelectAccount: { _ in },
            onOpenTransfer: {},
            onOpenSettings: {}
        ))
    }
}
#endif
