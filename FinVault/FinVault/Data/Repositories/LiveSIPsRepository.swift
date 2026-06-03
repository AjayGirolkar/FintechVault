import Foundation

/// PostgREST-backed SIPs. Reads `public.sips`; RLS scopes rows to `auth.uid()`.
///
/// `sip_status` is a DB enum (`active`/`paused`/`cancelled`) mapped to the domain's associated-value
/// `SIP.Status` — `cancelled` carries `cancelled_on` (a bare `date`, parsed via `DateOnly`).
///
/// `updateStatus` UPDATEs `status` (and `cancelled_on`) directly — the DB check constraint requires
/// `cancelled_on` to be set iff `status = 'cancelled'`, so the write body always sends the column
/// (a literal `null` when un-cancelling) rather than omitting it.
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
        let body: StatusUpdate
        switch status {
        case .active:
            body = StatusUpdate(status: "active", cancelledOn: nil)
        case .paused:
            body = StatusUpdate(status: "paused", cancelledOn: nil)
        case .cancelled(let date):
            body = StatusUpdate(status: "cancelled", cancelledOn: DateOnly.format(date))
        }
        try await rest.update(
            "sips",
            set: body,
            match: [("id", "eq.\(sipID.uuidString.lowercased())")]
        )
        return try await fetchDetail(sipID: sipID)
    }

    /// Encodes `cancelledOn` even when `nil` (as JSON `null`) so PATCH clears the column when
    /// un-cancelling — the synthesized `encodeIfPresent` would otherwise omit it and leave the
    /// stale date, violating `sips_cancelled_chk`.
    private struct StatusUpdate: Encodable {
        let status: String
        let cancelledOn: String?

        enum CodingKeys: String, CodingKey { case status, cancelledOn }

        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(status, forKey: .status)
            try c.encode(cancelledOn, forKey: .cancelledOn)
        }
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
