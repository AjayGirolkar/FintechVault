import Foundation
import AppIntents

/// The capability "how much have I spent", reusing `LoadSpendingInsightsUseCase` —
/// the very same use case that renders the Insights dashboard. The screen and the
/// assistant are now two presentations of one domain capability.
struct SpendingSummaryIntent: AppIntent {
    static var title: LocalizedStringResource = "Spending Summary"
    static var description = IntentDescription(
        "Summarize this month's spending, optionally for one category.",
        categoryName: "Insights"
    )
    static var openAppWhenRun = false

    @Parameter(title: "Category")
    var category: TransactionCategoryAppEnum?

    static var parameterSummary: some ParameterSummary {
        Summary("Summarize my spending on \(\.$category)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let insights = try await IntentDependencies.loadSpendingInsightsUseCase().execute(now: Date())

        let summary: String
        if let category {
            let domain = category.domain
            if let match = insights.categories.first(where: { $0.category == domain }) {
                let amount = IntentFormat.currency(match.total.amount, code: match.total.currencyCode)
                summary = "You've spent \(amount) on \(domain.rawValue) this month."
            } else {
                summary = "No \(domain.rawValue) spending recorded this month."
            }
        } else {
            let total = insights.currentMonthTotal
            let amount = IntentFormat.currency(total.amount, code: total.currencyCode)
            summary = "You've spent \(amount) so far this month across \(insights.categories.count) categories."
        }
        return .result(value: summary, dialog: IntentDialog(stringLiteral: summary))
    }
}
