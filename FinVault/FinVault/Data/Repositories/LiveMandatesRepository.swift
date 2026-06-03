import Foundation

/// PostgREST-backed autopay mandates. Reads `public.mandates`; RLS scopes rows to `auth.uid()`.
/// `mandate_frequency` / `mandate_status` DB labels match the domain rawValues.
///
/// `bill_id` is nullable in the DB (it `set null`s when its saved_bill is deleted) but the domain
/// `billID` is non-optional — an unlinked mandate substitutes a fresh UUID (the denormalised
/// `biller_name`/`biller_icon` keep it renderable).
///
/// `create` INSERTs a mandate (client-generated `id` so the new row is returned without a round-trip);
/// `revoke` UPDATEs `status = 'revoked'`. Owner INSERT/UPDATE policies exist in migration 0009.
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
        let userID = try await rest.currentUserID()
        let id = UUID()
        let createdAt = Date()
        let body = MandateInsert(
            id: id,
            userId: userID,
            billId: request.billID,
            billerName: request.billerName,
            billerIcon: request.billerIcon,
            maxAmountMinor: request.maxAmount.minorUnits,
            currency: request.maxAmount.currencyCode,
            frequency: request.frequency.rawValue,
            startDate: DateOnly.format(request.startDate),
            endDate: request.endDate.map(DateOnly.format),
            status: AutopayMandate.Status.active.rawValue
        )
        try await rest.insert(into: "mandates", body)
        return AutopayMandate(
            id: id,
            billID: request.billID,
            billerName: request.billerName,
            billerIcon: request.billerIcon,
            maxAmount: request.maxAmount,
            frequency: request.frequency,
            startDate: request.startDate,
            endDate: request.endDate,
            status: .active,
            createdAt: createdAt
        )
    }

    func revoke(id: UUID) async throws {
        try await rest.update(
            "mandates",
            set: StatusUpdate(status: AutopayMandate.Status.revoked.rawValue),
            match: [("id", "eq.\(id.uuidString.lowercased())")]
        )
    }

    private struct MandateInsert: Encodable {
        let id: UUID
        let userId: UUID
        let billId: UUID
        let billerName: String
        let billerIcon: String
        let maxAmountMinor: Int
        let currency: String
        let frequency: String
        let startDate: String
        let endDate: String?
        let status: String
    }

    private struct StatusUpdate: Encodable { let status: String }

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
