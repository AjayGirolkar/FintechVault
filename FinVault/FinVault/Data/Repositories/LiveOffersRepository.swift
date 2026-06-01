import Foundation

/// PostgREST-backed offers. Reads `public.offers` — a global catalog (no `user_id`) whose SELECT
/// policy is public and gated server-side on `is_active` + the `ends_at` window (migration 0009).
///
/// Needs an `OfferRow` DTO because the DB column `deeplink` (no underscore) does not bridge to the
/// domain `deepLink` through `convertFromSnakeCase`. The `offer_deeplink` enum labels
/// (`wealth/transactions/accounts/profile`) match `Offer.DeepLink` rawValues exactly — no mapper.
struct LiveOffersRepository: OffersRepositorying {
    private let rest: SupabaseREST

    init(rest: SupabaseREST) {
        self.rest = rest
    }

    private struct OfferRow: Decodable {
        let id: UUID
        let title: String
        let subtitle: String
        let ctaTitle: String
        let deeplink: String
    }

    func activeOffers(limit: Int) async throws -> [Offer] {
        let rows: [OfferRow] = try await rest.select(
            from: "offers",
            query: [
                ("select", "*"),
                ("is_active", "eq.true"),
                ("order", "created_at.desc"),
                ("limit", "\(limit)")
            ]
        )
        return rows.compactMap(Self.offer(from:))
    }

    private static func offer(from row: OfferRow) -> Offer? {
        guard let deepLink = Offer.DeepLink(rawValue: row.deeplink) else { return nil }
        return Offer(
            id: row.id,
            title: row.title,
            subtitle: row.subtitle,
            ctaTitle: row.ctaTitle,
            deepLink: deepLink
        )
    }
}
