import AppIntents

/// Registers the app's intents as Siri / Spotlight shortcuts with natural-language
/// phrases. This is the discovery surface: what the assistant can offer the user
/// without the user ever opening FinVault.
struct FinVaultShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: SearchTransactionsIntent(),
            phrases: [
                "Search my transactions in \(.applicationName)",
                "Find a transaction in \(.applicationName)"
            ],
            shortTitle: "Search Transactions",
            systemImageName: "magnifyingglass"
        )
        AppShortcut(
            intent: SpendingSummaryIntent(),
            phrases: [
                "How much did I spend in \(.applicationName)",
                "Show my spending in \(.applicationName)"
            ],
            shortTitle: "Spending Summary",
            systemImageName: "chart.pie"
        )
    }
}
