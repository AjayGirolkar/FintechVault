import Foundation

/// PostgREST-backed autopay mandates. Reads `public.mandates`; RLS scopes rows to `auth.uid()`.
/// `mandate_frequency` / `mandate_status` DB labels match the domain rawValues.
///
/// `bill_id` is nullable in the DB (it `set null`s when its saved_bill is deleted) but the domain
/// `billID` is non-optional — an unlinked mandate substitutes a fresh UUID (the denormalised
/// `biller_name`/`biller_icon` keep it renderable).
///
/// `create` / `revoke` are mutating writes and stay stubbed pending `SupabaseREST` writes / an Edge
/// Function — see `BACKEND_TODO.md` § Data layer migration.
struct LiveMandatesRepository: MandatesRepositorying {
    private let rest: SupabaseREST

    init(rest: SupabaseREST) {
        self.rest = rest
    }

    private struct MandateRow: Decodable {
        let id: UUID
        let billId: UUID?
        let billerName: String
        let billerIcon: String
        let maxAmountMinor: Int
        let currency: String
        let frequency: String
        let startDate: String   // bare `date`
        let endDate: String?    // bare `date`, nullable
        let status: String
        let createdAt: Date
    }

    func fetchAll() async throws -> [AutopayMandate] {
        let rows: [MandateRow] = try await rest.select(
            from: "mandates",
            query: [("select", "*"), ("order", "created_at.desc")]
        )
        return rows.compactMap(Self.mandate(from:))
    }

    func fetchDetail(id: UUID) async throws -> AutopayMandate? {
        let rows: [MandateRow] = try await rest.select(
            from: "mandates",
            query: [("select", "*"), ("id", "eq.\(id.uuidString.lowercased())")]
        )
        return rows.first.flatMap(Self.mandate(from:))
    }

    func create(_ request: NewMandateRequest) async throws -> AutopayMandate {
        // Write — needs SupabaseREST.insert / an Edge Function. Stub.
        throw NetworkError.invalidURL
    }

    func revoke(id: UUID) async throws {
        // Write — needs SupabaseREST.update / an Edge Function. Stub.
        throw NetworkError.invalidURL
    }

    private static func mandate(from row: MandateRow) -> AutopayMandate? {
        guard let frequency = AutopayMandate.Frequency(rawValue: row.frequency),
              let status = AutopayMandate.Status(rawValue: row.status) else { return nil }
        return AutopayMandate(
            id: row.id,
            billID: row.billId ?? UUID(),
            billerName: row.billerName,
            billerIcon: row.billerIcon,
            maxAmount: Money(amount: Decimal(row.maxAmountMinor) / 100, currencyCode: row.currency),
            frequency: frequency,
            startDate: DateOnly.parse(row.startDate) ?? Date(),
            endDate: row.endDate.flatMap(DateOnly.parse),
            status: status,
            createdAt: row.createdAt
        )
    }
}
