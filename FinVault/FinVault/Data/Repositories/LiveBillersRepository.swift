import Foundation

/// PostgREST-backed billers. Reads `public.billers` catalog + `public.saved_bills` (RLS-scoped to the
/// owner) directly via Supabase REST.
///
/// `fetchBill` remains stubbed — fetching a live bill from the biller is an external BBPS settlement
/// call, so it needs an Edge Function (see `BACKEND_TODO.md` § Data layer migration).
struct LiveBillersRepository: BillersRepositorying {
    private let rest: SupabaseREST

    init(rest: SupabaseREST) {
        self.rest = rest
    }

    private struct BillerRow: Decodable {
        let id: UUID
        let name: String
        let category: String
        let icon: String
        let regions: [String]
        let requiresConsumerNumber: Bool
        let consumerNumberLabel: String
    }

    /// `saved_bills` row. `biller_name` is denormalized for fast list render; `due_date` is a bare
    /// `date` (parsed via `DateOnly`); `amount_due_minor` is nullable paise.
    private struct SavedBillRow: Decodable {
        let id: UUID
        let billerName: String
        let nickname: String?
        let dueDate: String?
        let amountDueMinor: Int?
        let currency: String
    }

    func savedBills() async throws -> [SavedBill] {
        let rows: [SavedBillRow] = try await rest.select(
            from: "saved_bills",
            query: [("select", "*"), ("order", "due_date.asc")]
        )
        // Domain `SavedBill` requires a due date + amount; skip rows without a parseable due date.
        return rows.compactMap { row in
            guard let due = row.dueDate.flatMap(DateOnly.parse) else { return nil }
            return SavedBill(
                id: row.id,
                billerName: row.billerName,
                nickname: row.nickname,
                dueDate: due,
                amountDue: Money(amount: Decimal(row.amountDueMinor ?? 0) / 100, currencyCode: row.currency)
            )
        }
    }

    func billers(in category: Biller.Category) async throws -> [Biller] {
        let dbValue = Self.dbValue(for: category)
        let rows: [BillerRow] = try await rest.select(
            from: "billers",
            query: [
                ("select", "*"),
                ("is_active", "eq.true"),
                ("category", "eq.\(dbValue)")
            ]
        )
        return rows.compactMap { row in
            guard let cat = Self.swiftCategory(for: row.category) else { return nil }
            return Biller(
                id: row.id,
                name: row.name,
                category: cat,
                icon: row.icon,
                regions: row.regions,
                requiresConsumerNumber: row.requiresConsumerNumber,
                consumerNumberLabel: row.consumerNumberLabel
            )
        }
    }

    func fetchBill(billerID: UUID, consumerNumber: String) async throws -> BillFetchResult {
        // No PostgREST equivalent — needs Edge Function. Stub until built.
        throw NetworkError.invalidURL
    }

    // MARK: - Enum mapping
    // DB enum biller_category uses snake_case; Swift uses camelCase.

    private static func dbValue(for cat: Biller.Category) -> String {
        switch cat {
        case .creditCard:    return "credit_card"
        case .municipalTax:  return "municipal_tax"
        default:             return cat.rawValue
        }
    }

    private static func swiftCategory(for db: String) -> Biller.Category? {
        switch db {
        case "credit_card":   return .creditCard
        case "municipal_tax": return .municipalTax
        default:              return Biller.Category(rawValue: db)
        }
    }
}
