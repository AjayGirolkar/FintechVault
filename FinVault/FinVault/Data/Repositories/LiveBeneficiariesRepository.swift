import Foundation

/// PostgREST-backed beneficiaries. Reads `public.beneficiaries`; RLS scopes rows to `auth.uid()`.
/// No enums — direct column→property mapping via `convertFromSnakeCase`.
///
/// Writes (`add` / `update` / `remove` / `setFavourite`) stay stubbed pending `SupabaseREST` write
/// methods — see `BACKEND_TODO.md` § Data layer migration.
struct LiveBeneficiariesRepository: BeneficiariesRepositorying {
    private let rest: SupabaseREST

    init(rest: SupabaseREST) {
        self.rest = rest
    }

    private struct BeneficiaryRow: Decodable {
        let id: UUID
        let displayName: String
        let vpa: String?
        let isFavourite: Bool
        let bankName: String?
        let accountNumberSuffix: String?
        let ifsc: String?
    }

    func recentPayees(limit: Int) async throws -> [Beneficiary] {
        let rows: [BeneficiaryRow] = try await rest.select(
            from: "beneficiaries",
            query: [("select", "*"), ("order", "created_at.desc"), ("limit", "\(limit)")]
        )
        return rows.map(Self.beneficiary(from:))
    }

    func fetchAll() async throws -> [Beneficiary] {
        let rows: [BeneficiaryRow] = try await rest.select(
            from: "beneficiaries",
            query: [("select", "*"), ("order", "is_favourite.desc,display_name.asc")]
        )
        return rows.map(Self.beneficiary(from:))
    }

    func add(_ beneficiary: Beneficiary) async throws {
        throw NetworkError.invalidURL  // write — SupabaseREST.insert / Edge Function
    }

    func update(_ beneficiary: Beneficiary) async throws {
        throw NetworkError.invalidURL  // write — SupabaseREST.update / Edge Function
    }

    func remove(id: UUID) async throws {
        throw NetworkError.invalidURL  // write — SupabaseREST.delete / Edge Function
    }

    func setFavourite(id: UUID, isFavourite: Bool) async throws {
        throw NetworkError.invalidURL  // write — SupabaseREST.update / Edge Function
    }

    private static func beneficiary(from row: BeneficiaryRow) -> Beneficiary {
        Beneficiary(
            id: row.id,
            displayName: row.displayName,
            vpa: row.vpa,
            isFavourite: row.isFavourite,
            bankName: row.bankName,
            accountNumberSuffix: row.accountNumberSuffix,
            ifsc: row.ifsc
        )
    }
}
