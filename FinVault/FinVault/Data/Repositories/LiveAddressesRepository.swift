import Foundation

/// PostgREST-backed addresses. Reads `public.addresses`; RLS scopes rows to `auth.uid()`.
///
/// Writes (`upsert` / `delete` / `setPrimary`) stay stubbed until `SupabaseREST` gains
/// insert/update/delete — see `BACKEND_TODO.md` § Data layer migration.
struct LiveAddressesRepository: AddressesRepositorying {
    private let rest: SupabaseREST

    init(rest: SupabaseREST) {
        self.rest = rest
    }

    private struct AddressRow: Decodable {
        let id: UUID
        let label: String
        let line1: String
        let line2: String?
        let city: String
        let state: String
        let pincode: String
        let isPrimary: Bool
    }

    func fetchAll() async throws -> [Address] {
        let rows: [AddressRow] = try await rest.select(
            from: "addresses",
            query: [("select", "*"), ("order", "is_primary.desc")]
        )
        return rows.map { row in
            Address(
                id: row.id,
                label: row.label,
                line1: row.line1,
                line2: row.line2,
                city: row.city,
                state: row.state,
                pincode: row.pincode,
                isPrimary: row.isPrimary
            )
        }
    }

    func upsert(_ address: Address) async throws {
        throw NetworkError.invalidURL  // TODO: SupabaseREST.upsert — next session
    }

    func delete(id: UUID) async throws {
        throw NetworkError.invalidURL  // TODO: SupabaseREST.delete — next session
    }

    func setPrimary(id: UUID) async throws {
        throw NetworkError.invalidURL  // TODO: update is_primary (+ unset others) — next session
    }
}
