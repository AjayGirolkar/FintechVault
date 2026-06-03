import Foundation

/// PostgREST-backed holdings. Reads `public.holdings`; RLS scopes rows to `auth.uid()`.
///
/// `asset_class` is a DB enum in snake_case (`mutual_fund`, `fixed_deposit`, …) while the
/// Swift `AssetClass.rawValue` is a display string (`"Mutual Funds"`); the two are bridged by
/// the mapping helpers below — never change the domain enum's rawValue.
///
/// `fetchDetail` returns the holding plus its price history and the SIPs that feed it (reverse-lookup
/// on `sips.linked_holding_id`, resolved through the injected SIPs repo so the SIP→domain mapping is
/// reused, not duplicated — see `BACKEND_TODO.md` § Data layer migration).
struct LiveHoldingsRepository: HoldingsRepositorying {
    private let rest: SupabaseREST
    private let sips: any SIPsRepositorying

    init(rest: SupabaseREST, sips: any SIPsRepositorying) {
        self.rest = rest
        self.sips = sips
    }

    private struct HoldingRow: Decodable {
        let id: UUID
        let assetClass: String
        let symbol: String
        let name: String
        let quantity: Double
        let quantityUnit: String
        let averageBuyPriceMinor: Int
        let currentPriceMinor: Int
        let currentValueMinor: Int
        let investedValueMinor: Int
        let dayDeltaMinor: Int
        let dayDeltaPercent: Double
        let currency: String
    }

    private struct PriceRow: Decodable {
        let asOfDate: String  // bare `date` column — parsed manually (decoder is ISO8601)
        let price: Double
    }

    func fetchHoldings(for assetClass: AssetClass) async throws -> [Holding] {
        let rows: [HoldingRow] = try await rest.select(
            from: "holdings",
            query: [
                ("select", "*"),
                ("asset_class", "eq.\(Self.dbValue(for: assetClass))"),
                ("order", "current_value_minor.desc")
            ]
        )
        return rows.compactMap(Self.holding(from:))
    }

    func fetchDetail(holdingID: UUID) async throws -> HoldingDetail {
        async let historyTask = priceHistory(holdingID: holdingID)
        async let sipsTask = linkedSIPs(holdingID: holdingID)
        let rows: [HoldingRow] = try await rest.select(
            from: "holdings",
            query: [("select", "*"), ("id", "eq.\(holdingID.uuidString.lowercased())")]
        )
        guard let row = rows.first, let holding = Self.holding(from: row) else {
            _ = try? await historyTask
            _ = try? await sipsTask
            throw VaultError.validation(.unknown)
        }
        return HoldingDetail(
            holding: holding,
            priceHistory: try await historyTask,
            linkedSIPs: try await sipsTask
        )
    }

    /// Reverse-lookup: SIPs whose `linked_holding_id` is this holding. Filters the (cached) SIP list
    /// rather than re-querying `sips` directly, so the repo's SIP→domain mapping isn't duplicated.
    private func linkedSIPs(holdingID: UUID) async throws -> [SIP] {
        try await sips.fetchAll().filter { $0.linkedHoldingID == holdingID }
    }

    private func priceHistory(holdingID: UUID) async throws -> [PricePoint] {
        let rows: [PriceRow] = try await rest.select(
            from: "holding_price_history",
            query: [
                ("select", "as_of_date,price"),
                ("holding_id", "eq.\(holdingID.uuidString.lowercased())"),
                ("order", "as_of_date.asc")
            ]
        )
        return rows.compactMap { row in
            guard let date = DateOnly.parse(row.asOfDate) else { return nil }
            return PricePoint(date: date, price: row.price)
        }
    }

    private static func holding(from row: HoldingRow) -> Holding? {
        guard let cls = swiftAssetClass(for: row.assetClass) else { return nil }
        return Holding(
            id: row.id,
            assetClass: cls,
            symbol: row.symbol,
            name: row.name,
            quantity: row.quantity,
            quantityUnit: row.quantityUnit,
            averageBuyPrice: Money(amount: Decimal(row.averageBuyPriceMinor) / 100, currencyCode: row.currency),
            currentPrice: Money(amount: Decimal(row.currentPriceMinor) / 100, currencyCode: row.currency),
            currentValue: Money(amount: Decimal(row.currentValueMinor) / 100, currencyCode: row.currency),
            investedValue: Money(amount: Decimal(row.investedValueMinor) / 100, currencyCode: row.currency),
            dayDelta: Money(amount: Decimal(row.dayDeltaMinor) / 100, currencyCode: row.currency),
            dayDeltaPercent: row.dayDeltaPercent
        )
    }

    // MARK: - asset_class enum mapping (DB snake_case ↔ Swift display-string rawValue)

    static func dbValue(for cls: AssetClass) -> String {
        switch cls {
        case .stocks:       return "stocks"
        case .mutualFund:   return "mutual_fund"
        case .nps:          return "nps"
        case .epf:          return "epf"
        case .fixedDeposit: return "fixed_deposit"
        case .gold:         return "gold"
        case .cash:         return "cash"
        }
    }

    static func swiftAssetClass(for db: String) -> AssetClass? {
        switch db {
        case "stocks":        return .stocks
        case "mutual_fund":   return .mutualFund
        case "nps":           return .nps
        case "epf":           return .epf
        case "fixed_deposit": return .fixedDeposit
        case "gold":          return .gold
        case "cash":          return .cash
        default:              return nil
        }
    }
}
