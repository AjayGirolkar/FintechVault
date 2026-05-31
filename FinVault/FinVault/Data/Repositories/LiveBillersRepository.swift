import Foundation

/// PostgREST-backed billers. Reads `public.billers` catalog directly via Supabase REST.
///
/// `savedBills` and `fetchBill` remain stubbed (table read + RPC respectively, wired in
/// later sessions — see `BACKEND_TODO.md` § Data layer migration).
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

    func savedBills() async throws -> [SavedBill] {
        // TODO: query saved_bills joined w/ billers, filtered by auth.uid(). Next session.
        []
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
