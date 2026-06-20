import Foundation
import AppIntents

// MARK: - Dependency bridge
//
// App Intents are instantiated by the *system*, not by SwiftUI — they can run
// while the app's UI is not even on screen (Siri, Spotlight, background). So they
// can't reach the `AppContainer` held in `FinVaultApp`'s `@State`. This enum is the
// intent layer's own composition root: a lazy, main-actor-isolated container that
// resolves the same Domain use cases the UI uses. One graph, two entry points.
@MainActor
enum IntentDependencies {
    static let container = AppContainer()

    static var transactionsRepository: any TransactionsRepositorying { container.transactionsRepository }
    static var accountsRepository: any AccountsRepositorying { container.accountsRepository }
    static func loadSpendingInsightsUseCase() -> any LoadSpendingInsightsUseCasing {
        container.makeLoadSpendingInsightsUseCase()
    }
}

// MARK: - AppEnum mirrors of Domain enums
//
// Domain enums stay Foundation-only (architecture rule). These thin `AppEnum`
// mirrors give Siri/Shortcuts a typed, user-presentable vocabulary and map 1:1 back
// to the Domain via matching raw values.

enum TransactionCategoryAppEnum: String, AppEnum {
    case dining, groceries, shopping, transport, bills, transfers, income, other

    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Spending Category" }
    static var caseDisplayRepresentations: [TransactionCategoryAppEnum: DisplayRepresentation] {
        [
            .dining: "Dining", .groceries: "Groceries", .shopping: "Shopping",
            .transport: "Transport", .bills: "Bills", .transfers: "Transfers",
            .income: "Income", .other: "Other"
        ]
    }

    /// Bridge to the Domain enum. Raw values match `SpendCategory`, so this never fails.
    var domain: SpendCategory { SpendCategory(rawValue: rawValue) ?? .other }
}

enum TransactionDirectionAppEnum: String, AppEnum {
    case credit, debit

    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Money Direction" }
    static var caseDisplayRepresentations: [TransactionDirectionAppEnum: DisplayRepresentation] {
        [.credit: "Money in", .debit: "Money out"]
    }

    var domain: Transaction.Direction { self == .credit ? .credit : .debit }
}

// MARK: - Shared formatting

enum IntentFormat {
    static func currency(_ amount: Decimal, code: String = "INR") -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = code
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSDecimalNumber(decimal: amount)) ?? "\(amount)"
    }
}
