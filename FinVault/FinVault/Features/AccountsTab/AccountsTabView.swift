import SwiftUI

struct AccountsTabView: View {
    @Bindable var viewModel: AccountsTabViewModel
    @Environment(UserPreferences.self) private var preferences

    var body: some View {
        content
            .navigationTitle("Accounts")
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
            .refreshable { await viewModel.reload() }
            .accessibilityIdentifier("accounts.view")
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView()
        case .error(let error):
            ErrorView(error: error) { Task { await viewModel.reload() } }
        case .loaded(let accounts):
            List(accounts) { account in
                Button {
                    viewModel.selectAccount(account.id)
                } label: {
                    AccountRow(account: account, masked: preferences.hideAmounts)
                }
                .buttonStyle(.plain)
            }
            .listStyle(.insetGrouped)
        }
    }
}

private struct AccountRow: View {
    let account: Account
    let masked: Bool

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
            Text(masked ? "₹••••••" : account.balance.formatted(locale: Locale(identifier: "en_IN")))
                .font(.body.weight(.semibold))
                .monospacedDigit()
        }
        .padding(.vertical, 4)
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
#Preview {
    NavigationStack {
        AccountsTabView(viewModel: AccountsTabViewModel(
            loadDashboard: PreviewLoadDashboardUseCase(),
            onSelectAccount: { _ in }
        ))
    }
    .environment(UserPreferences())
}
#endif

