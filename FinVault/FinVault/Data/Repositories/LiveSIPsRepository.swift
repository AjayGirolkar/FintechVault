import Foundation

/// PostgREST-backed SIPs. Reads `public.sips`; RLS scopes rows to `auth.uid()`.
///
/// `sip_status` is a DB enum (`active`/`paused`/`cancelled`) mapped to the domain's associated-value
/// `SIP.Status` — `cancelled` carries `cancelled_on` (a bare `date`, parsed via `DateOnly`).
///
/// `updateStatus` is a mutating write and stays stubbed until `SupabaseREST` gains write methods
/// (or an Edge Function lands) — see `BACKEND_TODO.md` § Data layer migration.
struct LiveSIPsRepository: SIPsRepositorying {
    private let rest: SupabaseREST

    init(rest: SupabaseREST) {
        self.rest = rest
    }

    private struct SIPRow: Decodable {
        let id: UUID
        let fundName: String
        let monthlyAmountMinor: Int
        let currency: String
        let status: String
        let cancelledOn: String?          // bare `date`, set only when status = cancelled
        let startDate: String             // bare `date`
        let nextInstallmentDate: String?  // bare `date`
        let totalInstallments: Int
        let completedInstallments: Int
        let linkedHoldingId: UUID?
    }

    func fetchAll() async throws -> [SIP] {
        let rows: [SIPRow] = try await rest.select(
            from: "sips",
            query: [("select", "*"), ("order", "start_date.desc")]
        )
        return rows.compactMap(Self.sip(from:))
    }

    func fetchDetail(sipID: UUID) async throws -> SIP {
        let rows: [SIPRow] = try await rest.select(
            from: "sips",
            query: [("select", "*"), ("id", "eq.\(sipID.uuidString.lowercased())")]
        )
        guard let row = rows.first, let sip = Self.sip(from: row) else {
            throw VaultError.validation(.unknown)
        }
        return sip
    }

    func updateStatus(_ status: SIP.Status, sipID: UUID) async throws -> SIP {
        // Mutating write — needs SupabaseREST.update / an Edge Function (S8). Stub.
        throw NetworkError.invalidURL
    }

    private static func sip(from row: SIPRow) -> SIP? {
        let status: SIP.Status
        switch row.status {
        case "active":
            status = .active
        case "paused":
            status = .paused
        case "cancelled":
            status = .cancelled(on: row.cancelledOn.flatMap(DateOnly.parse) ?? Date())
        default:
            return nil
        }
        return SIP(
            id: row.id,
            fundName: row.fundName,
            monthlyAmount: Money(amount: Decimal(row.monthlyAmountMinor) / 100, currencyCode: row.currency),
            status: status,
            startDate: DateOnly.parse(row.startDate) ?? Date(),
            nextInstallmentDate: row.nextInstallmentDate.flatMap(DateOnly.parse),
            totalInstallments: row.totalInstallments,
            completedInstallments: row.completedInstallments,
            linkedHoldingID: row.linkedHoldingId
        )
    }
}
