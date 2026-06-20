import Foundation
import AppIntents

/// The capability "search my transactions", exposed as the app's public contract to
/// the assistant. The exact same `TransactionQuery` value type already powers Claude
/// tool-use in SmartSearch — here it powers Siri / Shortcuts. One domain filter, two
/// AI consumers. If a capability isn't an intent, the assistant can't see it.
struct SearchTransactionsIntent: AppIntent {
    static var title: LocalizedStringResource = "Search Transactions"
    static var description = IntentDescription(
        "Find transactions by merchant, category, direction, amount, or recency.",
        categoryName: "Transactions"
    )
    // Runs headless — the whole point is operating the app without a screen.
    static var openAppWhenRun = false

    @Parameter(title: "Merchant")
    var merchant: String?

    @Parameter(title: "Category")
    var category: TransactionCategoryAppEnum?

    @Parameter(title: "Direction")
    var direction: TransactionDirectionAppEnum?

    @Parameter(title: "Minimum amount")
    var minAmount: Double?

    @Parameter(title: "Within last N days")
    var withinDays: Int?

    static var parameterSummary: some ParameterSummary {
        Summary("Search transactions from \(\.$merchant)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let query = buildQuery()

        // Reuse the Domain repositories — no UI, no networking knowledge here.
        let accounts = try await IntentDependencies.accountsRepository.fetchAccounts()
        var all: [Transaction] = []
        for account in accounts {
            let chunk = try await IntentDependencies.transactionsRepository
                .transactions(for: account.id, limit: 500)
            all.append(contentsOf: chunk)
        }

        let matches = query.apply(to: all).sorted { $0.date > $1.date }
        let summary = Self.summarize(matches)
        return .result(value: summary, dialog: IntentDialog(stringLiteral: summary))
    }

    /// Maps the typed intent parameters onto the existing Domain filter.
    private func buildQuery() -> TransactionQuery {
        var query = TransactionQuery()
        query.merchant = merchant
        query.category = category?.domain
        query.direction = direction?.domain
        if let minAmount { query.minAmount = Decimal(minAmount) }
        if let withinDays, let from = Calendar.current.date(byAdding: .day, value: -withinDays, to: Date()) {
            query.fromDate = from
        }
        return query
    }

    private static func summarize(_ matches: [Transaction]) -> String {
        guard let newest = matches.first else { return "No matching transactions found." }
        let total = matches.reduce(Decimal.zero) { $0 + abs($1.amount.amount) }
        let amount = IntentFormat.currency(total, code: newest.amount.currencyCode)
        let noun = matches.count == 1 ? "transaction" : "transactions"
        return "Found \(matches.count) \(noun) totalling \(amount). Most recent: \(newest.merchant)."
    }
}
