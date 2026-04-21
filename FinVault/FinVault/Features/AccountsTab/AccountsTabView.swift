import SwiftUI

struct AccountsTabView: View {
    @Bindable var viewModel: AccountsTabViewModel
    @Environment(UserPreferences.self) private var preferences

    var body: some View {
        content
            .navigationTitle("Accounts")
            .navigationBarTitleDisplayMode(.large)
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
        case .loaded(let overview):
            loaded(overview)
        }
    }

    private func loaded(_ overview: AccountsOverview) -> some View {
        List {
            bankAccountsSection(overview.accounts)
            creditCardsSection(overview.creditCards)
            managementSection(overview)
        }
        .listStyle(.insetGrouped)
    }

    // MARK: – Bank accounts

    private func bankAccountsSection(_ accounts: [Account]) -> some View {
        Section {
            if accounts.isEmpty {
                EmptyStateRow(
                    title: "No bank accounts",
                    subtitle: "Link a bank account to get started",
                    systemImage: "building.columns"
                )
            } else {
                ForEach(accounts) { account in
                    Button { viewModel.selectAccount(account.id) } label: {
                        BankAccountRow(account: account, masked: preferences.hideAmounts)
                    }
                    .buttonStyle(.plain)
                }
            }
        } header: {
            SectionHeader(title: "Bank accounts", trailing: accounts.isEmpty ? nil : "\(accounts.count)")
        }
    }

    // MARK: – Credit cards

    private func creditCardsSection(_ cards: [CreditCard]) -> some View {
        Section {
            if cards.isEmpty {
                EmptyStateRow(
                    title: "No credit cards",
                    subtitle: "Your cards will appear here",
                    systemImage: "creditcard"
                )
            } else {
                ForEach(cards) { card in
                    Button { viewModel.selectCard(card.id) } label: {
                        CreditCardRow(card: card, masked: preferences.hideAmounts)
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                }
            }
        } header: {
            SectionHeader(title: "Credit cards", trailing: cards.isEmpty ? nil : "\(cards.count)")
        }
    }

    // MARK: – Management shortcuts

    private func managementSection(_ overview: AccountsOverview) -> some View {
        Section {
            NavigationRowButton(
                title: "Manage bills",
                systemImage: "doc.text.fill",
                badge: overview.savedBills.isEmpty ? nil : "\(overview.savedBills.count) due"
            ) { viewModel.openBillsManagement() }

            NavigationRowButton(
                title: "Autopay mandates",
                systemImage: "repeat.circle.fill",
                badge: overview.mandatesCount > 0 ? "\(overview.mandatesCount)" : nil
            ) { viewModel.openMandatesList() }

            NavigationRowButton(
                title: "Statements",
                systemImage: "list.bullet.rectangle.portrait.fill",
                badge: nil
            ) { viewModel.openStatements() }
        }
    }
}

// MARK: – Row components

private struct BankAccountRow: View {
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
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(account.displayName), ending \(account.accountNumberSuffix), balance \(masked ? "hidden" : account.balance.formatted(locale: Locale(identifier: "en_IN")))")
    }

    private var symbol: String {
        switch account.kind {
        case .checking:   return "banknote"
        case .savings:    return "building.columns"
        case .investment: return "chart.line.uptrend.xyaxis"
        }
    }
}

private struct CreditCardRow: View {
    let card: CreditCard
    let masked: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CompactCardFace(card: card)
                .frame(height: 100)
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(masked ? "Due ₹••••••" : "Due \(card.totalDue.formatted(locale: Locale(identifier: "en_IN")))")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                    Text("on \(card.dueDate, format: .dateTime.day().month())")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.top, 10)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(card.issuer) \(card.productName), \(card.network.rawValue.capitalized) card, ending \(card.lastFour), due \(masked ? "hidden" : card.totalDue.formatted(locale: Locale(identifier: "en_IN"))) on \(card.dueDate.formatted(date: .abbreviated, time: .omitted))")
    }
}

private struct NavigationRowButton: View {
    let title: String
    let systemImage: String
    let badge: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.accentColor.opacity(0.14))
                    .frame(width: 34, height: 34)
                    .overlay(
                        Image(systemName: systemImage)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.tint)
                    )
                Text(title)
                    .font(.body)
                Spacer()
                if let badge {
                    Text(badge)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color(.tertiarySystemBackground)))
                }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 2)
        }
        .buttonStyle(.plain)
    }
}

private struct EmptyStateRow: View {
    let title: String
    let subtitle: String
    let systemImage: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(.secondary)
            Text(title)
                .font(.subheadline.weight(.semibold))
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
    }
}

// MARK: – Compact card face (used in list row)

struct CompactCardFace: View {
    let card: CreditCard

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(gradientFill)

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(card.issuer.uppercased())
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white.opacity(0.7))
                        Text(card.productName)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    networkBadge
                }
                Spacer()
                HStack {
                    Text("•••• •••• •••• \(card.lastFour)")
                        .font(.system(.caption, design: .monospaced, weight: .medium))
                        .foregroundStyle(.white)
                    Spacer()
                    Text("\(String(format: "%02d", card.expiryMonth))/\(card.expiryYear % 100)")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.8))
                }
            }
            .padding(12)
        }
    }

    private var gradientFill: LinearGradient {
        switch card.gradientHint {
        case .teal:
            return LinearGradient(
                colors: [Color(red: 0.05, green: 0.52, blue: 0.48), Color(red: 0.04, green: 0.38, blue: 0.36)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .cobalt:
            return LinearGradient(
                colors: [Color(red: 0.18, green: 0.32, blue: 0.82), Color(red: 0.10, green: 0.18, blue: 0.60)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .graphite:
            return LinearGradient(
                colors: [Color(white: 0.22), Color(white: 0.12)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .rose:
            return LinearGradient(
                colors: [Color(red: 0.72, green: 0.15, blue: 0.22), Color(red: 0.52, green: 0.08, blue: 0.14)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        }
    }

    @ViewBuilder private var networkBadge: some View {
        switch card.network {
        case .visa:
            Text("VISA")
                .font(.system(.caption, design: .serif, weight: .bold))
                .italic()
                .foregroundStyle(.white)
        case .mastercard:
            HStack(spacing: -6) {
                Circle().fill(Color.red.opacity(0.85)).frame(width: 18, height: 18)
                Circle().fill(Color.orange.opacity(0.85)).frame(width: 18, height: 18)
            }
        case .rupay:
            Text("RuPay")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white)
        case .amex:
            Text("AMEX")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white)
        }
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        AccountsTabView(viewModel: {
            let vm = AccountsTabViewModel(useCase: PreviewLoadAccountsOverviewUseCase())
            return vm
        }())
    }
    .environment(UserPreferences())
}
#endif
