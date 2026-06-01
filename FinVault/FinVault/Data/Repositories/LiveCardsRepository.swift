import Foundation

/// PostgREST-backed cards. Reads `public.cards` (active rows only — `deleted_at is null`); RLS
/// scopes rows to `auth.uid()`. The `card_network` / `card_gradient_hint` DB enum labels match the
/// domain rawValues exactly, so no bespoke mapping is needed.
///
/// `fetchPAN` is a sensitive decrypt — the PAN is never stored, only a KMS `encrypted_pan_ref` — and
/// `recentTransactions` has no card→transaction link in the schema; both stay stubbed pending an
/// Edge Function. See `BACKEND_TODO.md` § Data layer migration.
struct LiveCardsRepository: CardsRepositorying {
    private let rest: SupabaseREST

    init(rest: SupabaseREST) {
        self.rest = rest
    }

    private struct CardRow: Decodable {
        let id: UUID
        let issuer: String
        let productName: String
        let lastFour: String
        let expiryMonth: Int
        let expiryYear: Int
        let network: String
        let gradientHint: String
        let outstandingMinor: Int
        let availableCreditMinor: Int
        let creditLimitMinor: Int
        let minimumDueMinor: Int
        let totalDueMinor: Int
        let dueDate: String?  // bare `date`, nullable
        let rewardPoints: Int
        let currency: String
    }

    func fetchAll() async throws -> [CreditCard] {
        let rows: [CardRow] = try await rest.select(
            from: "cards",
            query: [("select", "*"), ("deleted_at", "is.null"), ("order", "created_at.asc")]
        )
        return rows.compactMap(Self.card(from:))
    }

    func fetchDetail(id: UUID) async throws -> CreditCard? {
        let rows: [CardRow] = try await rest.select(
            from: "cards",
            query: [
                ("select", "*"),
                ("id", "eq.\(id.uuidString.lowercased())"),
                ("deleted_at", "is.null")
            ]
        )
        return rows.first.flatMap(Self.card(from:))
    }

    func fetchPAN(cardID: UUID) async throws -> String {
        // PAN is never stored (only a KMS cipher ref) — decrypt must be server-side. Stub.
        throw NetworkError.invalidURL
    }

    func recentTransactions(cardID: UUID, limit: Int) async throws -> [Transaction] {
        // No card→transaction link in schema; needs a card_transactions view / Edge Function.
        []
    }

    private static func card(from row: CardRow) -> CreditCard? {
        guard let network = CreditCard.Network(rawValue: row.network),
              let gradient = CreditCard.GradientHint(rawValue: row.gradientHint) else { return nil }
        return CreditCard(
            id: row.id,
            issuer: row.issuer,
            productName: row.productName,
            lastFour: row.lastFour,
            expiryMonth: row.expiryMonth,
            expiryYear: row.expiryYear,
            network: network,
            gradientHint: gradient,
            outstanding: Money(amount: Decimal(row.outstandingMinor) / 100, currencyCode: row.currency),
            availableCredit: Money(amount: Decimal(row.availableCreditMinor) / 100, currencyCode: row.currency),
            creditLimit: Money(amount: Decimal(row.creditLimitMinor) / 100, currencyCode: row.currency),
            minimumDue: Money(amount: Decimal(row.minimumDueMinor) / 100, currencyCode: row.currency),
            totalDue: Money(amount: Decimal(row.totalDueMinor) / 100, currencyCode: row.currency),
            dueDate: row.dueDate.flatMap(DateOnly.parse) ?? Date(),
            rewardPoints: row.rewardPoints
        )
    }
}
