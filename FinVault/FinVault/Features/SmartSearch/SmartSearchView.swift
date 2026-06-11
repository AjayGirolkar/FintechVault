import SwiftUI

struct SmartSearchView: View {
    @Bindable var viewModel: SmartSearchViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var inputFocused: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: FinSpacing.lg) {
                    searchField

                    switch viewModel.state {
                    case .idle:
                        if viewModel.showSuggestions { suggestions }
                    case .searching:
                        answerCard
                        ProgressView().frame(maxWidth: .infinity).padding(.top, FinSpacing.sm)
                    case .answered(_, let results):
                        answerCard
                        resultsSection(results)
                    case .failed(let error):
                        errorView(error)
                    }
                }
                .padding(FinSpacing.md)
            }
            .background(FinColors.background.ignoresSafeArea())
            .navigationTitle("Smart Search")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { viewModel.reset() } label: {
                        Image(systemName: "arrow.counterclockwise")
                    }
                    .disabled(viewModel.showSuggestions && viewModel.streamingAnswer.isEmpty)
                }
            }
            .onAppear { inputFocused = true }
        }
    }

    // MARK: - Search field

    private var searchField: some View {
        HStack(spacing: FinSpacing.sm) {
            Image(systemName: "sparkle.magnifyingglass")
                .foregroundStyle(FinColors.accent)
            TextField("Ask about your transactions…", text: $viewModel.queryText)
                .font(FinTypography.body())
                .focused($inputFocused)
                .submitLabel(.search)
                .onSubmit { viewModel.submit() }
                .disabled(viewModel.isSearching)
            if viewModel.isSearching {
                Button { viewModel.cancel() } label: {
                    Image(systemName: "stop.circle.fill")
                        .foregroundStyle(FinColors.textSecondary)
                }
            } else {
                Button { viewModel.submit() } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .foregroundStyle(FinColors.accent)
                }
                .disabled(viewModel.queryText.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(FinSpacing.md)
        .background(FinColors.card)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityIdentifier("smartSearch.input")
    }

    // MARK: - Suggestions

    private var suggestions: some View {
        VStack(alignment: .leading, spacing: FinSpacing.sm) {
            Text("Try asking")
                .font(FinTypography.caption())
                .foregroundStyle(FinColors.textSecondary)
            ForEach(viewModel.suggestions, id: \.self) { suggestion in
                Button { viewModel.runSuggestion(suggestion) } label: {
                    HStack {
                        Text(suggestion)
                            .font(FinTypography.body())
                            .foregroundStyle(FinColors.textPrimary)
                            .multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName: "arrow.up.left")
                            .font(FinTypography.caption())
                            .foregroundStyle(FinColors.textSecondary)
                    }
                    .padding(FinSpacing.md)
                    .frame(maxWidth: .infinity)
                    .background(FinColors.card)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Answer

    @ViewBuilder
    private var answerCard: some View {
        if !viewModel.streamingAnswer.isEmpty {
            FinCard {
                VStack(alignment: .leading, spacing: FinSpacing.xs) {
                    Label("FinAI", systemImage: "sparkles")
                        .font(FinTypography.caption())
                        .foregroundStyle(FinColors.accent)
                    Text(viewModel.streamingAnswer)
                        .font(FinTypography.body())
                        .foregroundStyle(FinColors.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .accessibilityIdentifier("smartSearch.answer")
        }
    }

    // MARK: - Results

    @ViewBuilder
    private func resultsSection(_ results: [Transaction]) -> some View {
        if results.isEmpty {
            VStack(spacing: FinSpacing.sm) {
                Image(systemName: "tray")
                    .font(.system(size: 28))
                    .foregroundStyle(FinColors.textSecondary)
                Text("No matching transactions")
                    .font(FinTypography.body())
                    .foregroundStyle(FinColors.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, FinSpacing.lg)
        } else {
            VStack(alignment: .leading, spacing: FinSpacing.sm) {
                FinSectionHeader(title: "\(results.count) matching", actionTitle: nil, action: nil)
                VStack(spacing: 0) {
                    ForEach(Array(results.enumerated()), id: \.element.id) { index, txn in
                        SmartSearchRow(transaction: txn)
                        if index < results.count - 1 {
                            Divider().padding(.leading, 52)
                        }
                    }
                }
                .background(FinColors.card)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
    }

    // MARK: - Error

    private func errorView(_ error: AIError) -> some View {
        VStack(spacing: FinSpacing.sm) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 28))
                .foregroundStyle(FinColors.textSecondary)
            Text(error.errorDescription ?? "Something went wrong.")
                .font(FinTypography.body())
                .foregroundStyle(FinColors.textSecondary)
                .multilineTextAlignment(.center)
            FinSecondaryButton(title: "Try again") { viewModel.submit() }
                .frame(maxWidth: 220)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, FinSpacing.lg)
    }
}

// MARK: - Transaction row

private struct SmartSearchRow: View {
    let transaction: Transaction

    private var category: SpendCategory { SpendCategory.categorize(merchant: transaction.merchant) }

    var body: some View {
        HStack(spacing: FinSpacing.sm) {
            ZStack {
                Circle()
                    .fill(FinColors.accentSoft)
                    .frame(width: 36, height: 36)
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(FinColors.accent)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.merchant)
                    .font(FinTypography.body())
                    .foregroundStyle(FinColors.textPrimary)
                    .lineLimit(1)
                Text("\(category.displayName) · \(transaction.date.formatted(date: .abbreviated, time: .omitted))")
                    .font(FinTypography.caption())
                    .foregroundStyle(FinColors.textSecondary)
            }
            Spacer()
            Text(amountString)
                .font(.system(size: 15, weight: .semibold).monospacedDigit())
                .foregroundStyle(FinColors.textPrimary)
        }
        .padding(.horizontal, FinSpacing.md)
        .padding(.vertical, FinSpacing.sm)
        .accessibilityElement(children: .combine)
    }

    private var icon: String {
        switch category {
        case .dining:     return "fork.knife"
        case .groceries:  return "cart"
        case .shopping:   return "bag"
        case .transport:  return "car"
        case .bills:      return "bolt"
        case .transfers:  return "arrow.left.arrow.right"
        case .income:     return "arrow.down.circle"
        case .other:      return "creditcard"
        }
    }

    private var amountString: String {
        let sign = transaction.direction == .credit ? "+" : "−"
        return sign + transaction.amount.formatted()
    }
}

#if DEBUG
#Preview {
    SmartSearchView(viewModel: SmartSearchViewModel(
        client: PreviewSmartSearchClient(),
        transactionsRepository: PreviewTransactionsRepo(),
        accountsRepository: PreviewAccountsRepo()
    ))
}

private struct PreviewSmartSearchClient: SmartSearchAIClienting {
    func answer(
        query: String,
        runTool: @Sendable (TransactionQuery) async throws -> String,
        onText: @Sendable @escaping (String) -> Void
    ) async throws -> TransactionQuery? {
        var q = TransactionQuery()
        q.category = .dining
        _ = try? await runTool(q)
        for word in "You spent ₹2,340 across 4 dining transactions last month.".split(separator: " ") {
            onText(String(word) + " ")
            try? await Task.sleep(nanoseconds: 40_000_000)
        }
        return q
    }
}

private struct PreviewTransactionsRepo: TransactionsRepositorying {
    func transactions(for accountID: UUID, limit: Int) async throws -> [Transaction] {
        [
            Transaction(id: UUID(), accountID: accountID, date: .now, merchant: "Swiggy", memo: nil,
                        amount: Money(amount: 540), direction: .debit),
            Transaction(id: UUID(), accountID: accountID, date: .now.addingTimeInterval(-86400), merchant: "Zomato", memo: nil,
                        amount: Money(amount: 800), direction: .debit)
        ]
    }
    func append(_ transaction: Transaction) async throws {}
}

private struct PreviewAccountsRepo: AccountsRepositorying {
    func fetchAccounts() async throws -> [Account] {
        [Account(id: UUID(), kind: .checking, displayName: "Everyday", accountNumberSuffix: "1234", balance: Money(amount: 50000))]
    }
    func balanceHistory(for accountID: UUID, days: Int) async throws -> [BalancePoint] { [] }
    func netWorthHistory(days: Int) async throws -> [BalancePoint] { [] }
    func applyTransfer(from sourceID: UUID, to destinationID: UUID, amount: Money) async throws {}
}
#endif
