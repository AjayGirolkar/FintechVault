import SwiftUI

struct TransactionsRootView: View {
    @State private var viewModel: TransactionsTabViewModel
    private let coordinator: TransactionsTabCoordinator

    init(coordinator: TransactionsTabCoordinator) {
        self.coordinator = coordinator
        let container = coordinator.appContainer
        _viewModel = State(initialValue: TransactionsTabViewModel(
            loadHistory: container.makeLoadTransactionHistoryUseCase(),
            beneficiariesRepository: container.beneficiariesRepository,
            billersRepository: container.billersRepository,
            onNavigate: { [weak coordinator] action in
                guard let coordinator else { return }
                switch action {
                case .hero(let h):
                    switch h {
                    case .scan:    coordinator.startScanAndPay()
                    case .upi:     coordinator.startSendToUPIID()
                    case .bank:    coordinator.startBankTransfer()
                    case .contact: coordinator.startSendToContact()
                    }
                case .category(let c):
                    switch c {
                    case .bills:    coordinator.openBillsHome()
                    case .recharge: coordinator.openRechargeHome()
                    case .travel:   coordinator.openTravelHome()
                    case .request:  coordinator.openRequestMoney()
                    }
                case .recentPayee(let payee): coordinator.openFromRecentPayee(payee)
                case .receiptDetail(let r):   coordinator.openTransactionDetail(receipt: r)
                case .seeAllHistory:          coordinator.openHistory()
                }
            }
        ))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                heroRow
                    .padding(.horizontal)
                    .padding(.top, 16)

                Divider().padding(.vertical, 12)

                categoryGrid
                    .padding(.horizontal)

                switch viewModel.state {
                case .loading:
                    ProgressView().padding(.top, 40)
                case .loaded(let receipts, let payees, _):
                    if !payees.isEmpty {
                        recentPayeesRow(payees)
                    }
                    recentTransactionsSection(receipts)
                case .error(let error):
                    ErrorView(error: error, retry: { Task { await viewModel.onAppear() } })
                        .padding(.top, 40)
                }
            }
        }
        .navigationTitle("Pay")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    coordinator.startSmartSearch()
                } label: {
                    Image(systemName: "sparkle.magnifyingglass")
                }
                .accessibilityLabel("Smart search")
                .accessibilityIdentifier("transactions.smartSearch")
            }
        }
        .task { await viewModel.onAppear() }
        .accessibilityIdentifier("transactions.root")
    }

    // MARK: - Hero row

    private var heroRow: some View {
        HStack(spacing: 12) {
            HeroButton(icon: "qrcode.viewfinder", label: "Scan") { viewModel.heroAction(.scan) }
            HeroButton(icon: "at",                label: "UPI ID") { viewModel.heroAction(.upi) }
            HeroButton(icon: "building.columns",  label: "Bank") { viewModel.heroAction(.bank) }
            HeroButton(icon: "person.crop.circle",label: "Contact") { viewModel.heroAction(.contact) }
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: - Category grid

    private var categoryGrid: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Categories")
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach([
                    TransactionsTabViewModel.CategoryItem.bills,
                    .recharge,
                    .travel,
                    .request
                ], id: \.title) { item in
                    CategoryCard(item: item) { viewModel.categoryTapped(item) }
                }
            }
        }
    }

    // MARK: - Recent payees

    private func recentPayeesRow(_ payees: [Beneficiary]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "Recent").padding(.horizontal)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    ForEach(payees) { payee in
                        Button { viewModel.recentPayeeTapped(payee) } label: {
                            PayeeAvatar(payee: payee)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Pay \(payee.displayName)")
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 4)
            }
        }
        .padding(.top, 8)
    }

    // MARK: - Recent transactions

    private func recentTransactionsSection(_ receipts: [PaymentReceipt]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                SectionHeader(title: "Recent transactions")
                Spacer()
                Button("See all") { viewModel.seeAllHistoryTapped() }
                    .font(.subheadline)
                    .foregroundStyle(.tint)
                    .accessibilityLabel("See all transactions")
            }
            .padding(.horizontal)
            .padding(.top, 8)

            if receipts.isEmpty {
                FinEmptyState(
                    icon: "list.bullet.rectangle.portrait",
                    title: "No transactions yet",
                    message: "When you send or receive money, it shows up here."
                )
            } else {
                ForEach(receipts) { receipt in
                    Button { viewModel.receiptTapped(receipt) } label: {
                        PaymentReceiptRow(receipt: receipt)
                    }
                    .buttonStyle(.plain)
                    Divider().padding(.leading, 56)
                }
            }
        }
        .padding(.bottom, 24)
    }
}

// MARK: - Sub-views

private struct HeroButton: View {
    let icon: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    Circle()
                        .fill(Color(.systemGroupedBackground))
                        .frame(width: 56, height: 56)
                    Image(systemName: icon)
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(.tint)
                }
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.primary)
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(label)
    }
}

private struct CategoryCard: View {
    let item: TransactionsTabViewModel.CategoryItem
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: item.icon)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(.tint)
                    .frame(width: 28)
                Text(item.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.title)
    }
}

private struct PayeeAvatar: View {
    let payee: Beneficiary

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .fill(Color.teal.opacity(0.15))
                    .frame(width: 48, height: 48)
                Text(payee.displayName.prefix(1).uppercased())
                    .font(.headline)
                    .foregroundStyle(.teal)
            }
            Text(payee.displayName.components(separatedBy: " ").first ?? payee.displayName)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(width: 60)
    }
}

struct PaymentReceiptRow: View {
    let receipt: PaymentReceipt

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(receipt.kind.tintColor.opacity(0.12))
                    .frame(width: 40, height: 40)
                Image(systemName: receipt.kind.icon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(receipt.kind.tintColor)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(receipt.counterpartyName)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                Text(receipt.completedAt.formatted(.relative(presentation: .named)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text("−" + receipt.amount.formatted())
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(receipt.counterpartyName), \(receipt.amount.formatted()), \(receipt.completedAt.formatted(.relative(presentation: .named)))")
    }
}

private extension PaymentReceipt.Kind {
    var icon: String {
        switch self {
        case .upiSend:      return "arrow.up.circle.fill"
        case .upiCollect:   return "arrow.down.circle.fill"
        case .bankTransfer: return "building.columns.fill"
        case .billPayment:  return "doc.text.fill"
        case .recharge:     return "bolt.fill"
        case .trainBooking: return "tram.fill"
        case .flightBooking: return "airplane"
        }
    }

    var tintColor: Color {
        switch self {
        case .upiSend:      return FinColors.warning
        case .upiCollect:   return FinColors.gain
        case .bankTransfer: return .blue
        case .billPayment:  return .purple
        case .recharge:     return .yellow
        case .trainBooking: return .teal
        case .flightBooking: return .indigo
        }
    }
}
