import Foundation
import OSLog

/// Anthropic tool-use definition + executor for natural-language transaction search.
///
/// Flow: Claude receives `definition` (the tool schema). When it decides to query,
/// it emits a `tool_use` block whose `input` we decode into a `TransactionQuery`
/// (`decodeQuery`). We run the query against the repository (`execute`) and hand the
/// matching rows back as a JSON `tool_result` (`encodeResult`). Claude then writes the
/// final natural-language answer.
enum SmartSearchTool {
    static let name = "queryTransactions"

    /// The JSON schema sent to Anthropic in the request's `tools` array.
    /// `direction` is constrained to credit/debit; `category` to the SpendCategory cases.
    static var definition: ToolDefinition {
        ToolDefinition(
            name: name,
            description: """
            Search the user's transactions with optional filters. Omit any filter you do not \
            need. Dates are ISO-8601 (yyyy-MM-dd). Returns matching transactions as JSON so you \
            can summarise spend, count, totals, or list them.
            """,
            inputSchema: .object(
                properties: [
                    "category": .enumString(
                        SpendCategory.allCases.map(\.rawValue),
                        description: "Spending category inferred from the merchant."
                    ),
                    "merchant": .string(description: "Substring of the merchant name, case-insensitive."),
                    "direction": .enumString(
                        ["credit", "debit"],
                        description: "credit = money in, debit = money out."
                    ),
                    "fromDate": .string(description: "Inclusive lower bound, yyyy-MM-dd."),
                    "toDate": .string(description: "Inclusive upper bound, yyyy-MM-dd."),
                    "minAmount": .number(description: "Minimum absolute amount in rupees.")
                ],
                required: []
            )
        )
    }

    // MARK: - Decoding Claude's tool input

    /// Decodes the raw `input` object Claude sends in a `tool_use` block.
    /// Tolerant: unknown/missing keys are ignored, dates parsed leniently.
    static func decodeQuery(from input: [String: JSONValue]) -> TransactionQuery {
        var query = TransactionQuery()

        if let raw = input["category"]?.stringValue {
            query.category = SpendCategory(rawValue: raw.lowercased())
        }
        if let raw = input["merchant"]?.stringValue, !raw.isEmpty {
            query.merchant = raw
        }
        if let raw = input["direction"]?.stringValue {
            query.direction = Transaction.Direction(rawValue: raw.lowercased())
        }
        if let raw = input["fromDate"]?.stringValue {
            query.fromDate = Self.parseDate(raw)
        }
        if let raw = input["toDate"]?.stringValue {
            query.toDate = Self.parseDate(raw)?.endOfDay
        }
        if let value = input["minAmount"]?.decimalValue {
            query.minAmount = value
        }
        return query
    }

    // MARK: - Executing the query

    /// Runs the decoded query against the repository (fetch-then-filter in memory,
    /// since the repo exposes no date-range/cursor). Returns matching rows newest-first.
    static func execute(
        query: TransactionQuery,
        accountID: UUID,
        repository: any TransactionsRepositorying,
        fetchLimit: Int = 500
    ) async throws -> [Transaction] {
        let all = try await repository.transactions(for: accountID, limit: fetchLimit)
        return query.apply(to: all).sorted { $0.date > $1.date }
    }

    // MARK: - Encoding the tool_result

    /// Serialises the matched rows into the JSON string returned to Claude as a
    /// `tool_result`. Caps the row list so the context stays small; always reports the
    /// full count and total so summaries stay accurate even when truncated.
    static func encodeResult(_ transactions: [Transaction], rowCap: Int = 40) -> String {
        let total = transactions.reduce(Decimal.zero) { $0 + abs($1.amount.amount) }
        let rows = transactions.prefix(rowCap).map { txn in
            ResultRow(
                date: Self.isoFormatter.string(from: txn.date),
                merchant: txn.merchant,
                category: SpendCategory.categorize(merchant: txn.merchant).rawValue,
                direction: txn.direction.rawValue,
                amount: NSDecimalNumber(decimal: abs(txn.amount.amount)).doubleValue,
                currency: txn.amount.currencyCode
            )
        }
        let payload = ResultPayload(
            count: transactions.count,
            totalAmount: NSDecimalNumber(decimal: total).doubleValue,
            currency: transactions.first?.amount.currencyCode ?? "INR",
            truncated: transactions.count > rowCap,
            transactions: Array(rows)
        )
        guard let data = try? JSONEncoder().encode(payload),
              let json = String(data: data, encoding: .utf8) else {
            return #"{"count":0,"transactions":[]}"#
        }
        return json
    }

    // MARK: - Helpers

    static let isoFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static func parseDate(_ string: String) -> Date? {
        isoFormatter.date(from: String(string.prefix(10)))
    }
}

// MARK: - Result DTOs (JSON shape Claude consumes)

private struct ResultPayload: Encodable {
    let count: Int
    let totalAmount: Double
    let currency: String
    let truncated: Bool
    let transactions: [ResultRow]
}

private struct ResultRow: Encodable {
    let date: String
    let merchant: String
    let category: String
    let direction: String
    let amount: Double
    let currency: String
}

private extension Date {
    /// End of this calendar day in the current time zone, so an inclusive `toDate`
    /// captures transactions timestamped later that day.
    var endOfDay: Date {
        let cal = Calendar.current
        let start = cal.startOfDay(for: self)
        return cal.date(byAdding: DateComponents(day: 1, second: -1), to: start) ?? self
    }
}
