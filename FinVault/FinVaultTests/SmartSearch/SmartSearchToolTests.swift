import Foundation
import Testing
@testable import FinVault

@Suite("SmartSearchTool")
struct SmartSearchToolTests {

    // MARK: - Tool-arg decoding

    @Test func decodes_full_input_into_query() {
        let input: [String: JSONValue] = [
            "category": .string("dining"),
            "merchant": .string("Swiggy"),
            "direction": .string("debit"),
            "fromDate": .string("2026-05-01"),
            "toDate": .string("2026-05-31"),
            "minAmount": .number(250)
        ]
        let query = SmartSearchTool.decodeQuery(from: input)
        #expect(query.category == .dining)
        #expect(query.merchant == "Swiggy")
        #expect(query.direction == .debit)
        #expect(query.minAmount == Decimal(250))
        #expect(query.fromDate != nil)
        #expect(query.toDate != nil)
    }

    @Test func decodes_empty_input_into_empty_query() {
        let query = SmartSearchTool.decodeQuery(from: [:])
        #expect(query == TransactionQuery())
    }

    @Test func ignores_unknown_category_and_direction() {
        let input: [String: JSONValue] = [
            "category": .string("rocketscience"),
            "direction": .string("sideways")
        ]
        let query = SmartSearchTool.decodeQuery(from: input)
        #expect(query.category == nil)
        #expect(query.direction == nil)
    }

    @Test func decodes_min_amount_from_string() {
        let query = SmartSearchTool.decodeQuery(from: ["minAmount": .string("1500")])
        #expect(query.minAmount == Decimal(1500))
    }

    @Test func tool_definition_has_expected_name_and_enum_values() throws {
        #expect(SmartSearchTool.definition.name == "queryTransactions")
        let data = try JSONEncoder().encode(SmartSearchTool.definition)
        let json = String(data: data, encoding: .utf8) ?? ""
        #expect(json.contains("queryTransactions"))
        #expect(json.contains("input_schema"))
        #expect(json.contains("dining"))      // category enum present
        #expect(json.contains("credit"))      // direction enum present
    }

    // MARK: - Execute + encode

    @Test func execute_filters_via_repository_and_sorts_newest_first() async throws {
        let repo = MockSmartSearchTransactionsRepo(rows: SmartSearchFixtures.mixed)
        var query = TransactionQuery(); query.direction = .debit
        let result = try await SmartSearchTool.execute(
            query: query,
            accountID: SmartSearchFixtures.account,
            repository: repo
        )
        #expect(result.count == 4)
        // newest-first: Uber (1 day ago) before Swiggy (2) before Amazon (5) before BigBasket (10)
        #expect(result.first?.merchant == "Uber")
        #expect(repo.lastLimit == 500)
    }

    @Test func encodeResult_reports_count_and_total() throws {
        let json = SmartSearchTool.encodeResult(SmartSearchFixtures.mixed)
        let obj = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any]
        #expect((obj?["count"] as? Int) == 5)
        let total = obj?["totalAmount"] as? Double ?? 0
        #expect(total == 540 + 1200 + 230 + 980 + 90000)
        #expect((obj?["truncated"] as? Bool) == false)
    }

    @Test func encodeResult_caps_rows_and_flags_truncation() throws {
        let many = (0..<60).map { SmartSearchFixtures.txn(merchant: "Shop \($0)", amount: 10) }
        let json = SmartSearchTool.encodeResult(many, rowCap: 40)
        let obj = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any]
        #expect((obj?["count"] as? Int) == 60)
        #expect((obj?["truncated"] as? Bool) == true)
        let rows = obj?["transactions"] as? [[String: Any]]
        #expect(rows?.count == 40)
    }
}
