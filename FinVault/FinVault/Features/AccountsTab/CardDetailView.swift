import SwiftUI

struct CardDetailView: View {
    @Bindable var viewModel: CardDetailViewModel
    @Environment(UserPreferences.self) private var preferences

    var body: some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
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

    private func loaded(_ detail: CardDetail) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                bigCardFace(detail.card)
                    .padding(.horizontal, 16)
                    .padding(.top, 16)

                financialSummary(detail.card)
                    .padding(.horizontal, 16)
                    .padding(.top, 20)

                payNowButton
                    .padding(.horizontal, 16)
                    .padding(.top, 14)

                miniStatement(detail.recentTransactions)
                    .padding(.top, 20)

                viewStatementsButton
                    .padding(.horizontal, 16)
                    .padding(.vertical, 20)
            }
        }
        .navigationTitle("\(detail.card.issuer) \(detail.card.productName)")
    }

    // MARK: – Big card face

    private func bigCardFace(_ card: CreditCard) -> some View {
        BigCardFace(
            card: card,
            panState: viewModel.panState,
            maskCountdown: viewModel.maskCountdown,
            onReveal: { Task { await viewModel.tapRevealPAN() } }
        )
        .frame(height: 200)
        .shadow(color: .black.opacity(0.18), radius: 18, x: 0, y: 8)
    }

    // MARK: – Financial summary

    private func financialSummary(_ card: CreditCard) -> some View {
        VStack(spacing: 0) {
            SummaryRow(
                label: "Outstanding",
                value: preferences.hideAmounts ? "₹••••••" : card.outstanding.formatted(locale: .init(identifier: "en_IN")),
                highlight: true
            )
            Divider().padding(.leading, 16)
            SummaryRow(
                label: "Available credit",
                value: preferences.hideAmounts ? "₹••••••" : "\(card.availableCredit.formatted(locale: .init(identifier: "en_IN"))) of \(card.creditLimit.formatted(locale: .init(identifier: "en_IN")))",
                highlight: false
            )
            Divider().padding(.leading, 16)
            SummaryRow(
                label: "Minimum due",
                value: preferences.hideAmounts ? "₹••••••" : card.minimumDue.formatted(locale: .init(identifier: "en_IN")),
                highlight: false
            )
            Divider().padding(.leading, 16)
            SummaryRow(
                label: "Due date",
                value: card.dueDate.formatted(date: .abbreviated, time: .omitted),
                highlight: false
            )
            Divider().padding(.leading, 16)
            SummaryRow(
                label: "Reward points",
                value: "\(card.rewardPoints.formatted()) pts",
                highlight: false
            )
        }
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
    }

    // MARK: – Pay now

    private var payNowButton: some View {
        Button { viewModel.tapPayNow() } label: {
            Label("Pay now", systemImage: "arrow.up.circle.fill")
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.accentColor)
                )
                .foregroundStyle(.white)
        }
        .accessibilityLabel("Pay credit card bill")
        .accessibilityHint("Opens bill payment")
    }

    // MARK: – Mini statement

    private func miniStatement(_ transactions: [Transaction]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Recent transactions")
                    .font(.headline)
                Spacer()
                Button("See all") { }
                    .font(.subheadline)
                    .foregroundStyle(.tint)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)

            if transactions.isEmpty {
                Text("No transactions yet")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
            } else {
                ForEach(transactions) { txn in
                    Button { viewModel.tapTransaction(txn.id) } label: {
                        TransactionRow(txn: txn, masked: preferences.hideAmounts)
                    }
                    .buttonStyle(.plain)

                    if txn.id != transactions.last?.id {
                        Divider().padding(.leading, 56)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: – View statements

    private var viewStatementsButton: some View {
        Button { viewModel.tapViewStatements() } label: {
            Label("View statements", systemImage: "list.bullet.rectangle.portrait")
                .font(.body.weight(.medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(.secondarySystemBackground))
                )
                .foregroundStyle(.primary)
        }
    }
}

// MARK: – Big card face component

private struct BigCardFace: View {
    let card: CreditCard
    let panState: CardDetailViewModel.PANRevealState
    let maskCountdown: Int
    let onReveal: () -> Void

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(gradientFill)

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(card.issuer.uppercased())
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white.opacity(0.65))
                        Text(card.productName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    networkBadge
                }

                Spacer()

                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        panDisplay
                        Text("Exp \(String(format: "%02d", card.expiryMonth))/\(card.expiryYear % 100)")
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                    Spacer()
                    revealButton
                }
            }
            .padding(18)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
    }

    @ViewBuilder private var panDisplay: some View {
        switch panState {
        case .masked:
            Text("•••• •••• •••• \(card.lastFour)")
                .font(.system(.body, design: .monospaced, weight: .semibold))
                .foregroundStyle(.white)
        case .revealing:
            ProgressView()
                .tint(.white)
        case .revealed(let pan):
            VStack(alignment: .leading, spacing: 2) {
                Text(pan)
                    .font(.system(.body, design: .monospaced, weight: .semibold))
                    .foregroundStyle(.white)
                Text("Hides in \(maskCountdown)s")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.7))
            }
        case .lockout:
            Text("•••• •••• •••• \(card.lastFour)")
                .font(.system(.body, design: .monospaced, weight: .semibold))
                .foregroundStyle(.white)
        }
    }

    @ViewBuilder private var revealButton: some View {
        if case .revealed = panState { EmptyView() } else {
            Button(action: onReveal) {
                Label("Reveal", systemImage: "faceid")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(.white.opacity(0.2)))
                    .foregroundStyle(.white)
            }
            .disabled(panState == .revealing)
            .accessibilityLabel("Reveal card number. Biometric authentication required.")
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
                .font(.system(.subheadline, design: .serif, weight: .bold))
                .italic()
                .foregroundStyle(.white)
        case .mastercard:
            HStack(spacing: -8) {
                Circle().fill(Color.red.opacity(0.85)).frame(width: 24, height: 24)
                Circle().fill(Color.orange.opacity(0.85)).frame(width: 24, height: 24)
            }
        case .rupay:
            Text("RuPay")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
        case .amex:
            Text("AMEX")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
        }
    }

    private var accessibilityLabel: String {
        switch panState {
        case .revealed(let pan):
            return "Card number revealed: \(pan). Will be hidden in \(maskCountdown) seconds."
        default:
            return "\(card.issuer) \(card.productName), \(card.network.rawValue.capitalized) card, ending \(card.lastFour), expiry \(String(format: "%02d", card.expiryMonth)) \(card.expiryYear)."
        }
    }
}

// MARK: – Summary row

private struct SummaryRow: View {
    let label: String
    let value: String
    let highlight: Bool

    var body: some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline.weight(highlight ? .bold : .medium))
                .monospacedDigit()
                .foregroundStyle(highlight ? Color.primary : Color.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

// MARK: – Transaction row

private struct TransactionRow: View {
    let txn: Transaction
    let masked: Bool

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(.tertiarySystemBackground))
                .frame(width: 38, height: 38)
                .overlay(
                    Image(systemName: "creditcard")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.secondary)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(txn.merchant)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                Text(txn.date, format: .dateTime.day().month())
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(masked ? "₹••••" : txn.amount.formatted(locale: .init(identifier: "en_IN")))
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(txn.direction == .debit ? Color.primary : Color.green)
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(txn.merchant), \(masked ? "amount hidden" : txn.amount.formatted(locale: .init(identifier: "en_IN"))), \(txn.date.formatted(date: .abbreviated, time: .omitted))")
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        CardDetailView(viewModel: CardDetailViewModel(
            cardID: MockCardsRepository.card1ID,
            loadDetail: PreviewLoadCardDetailUseCase(),
            revealPAN: PreviewRevealCardPANUseCase()
        ))
    }
    .environment(UserPreferences())
}
#endif
