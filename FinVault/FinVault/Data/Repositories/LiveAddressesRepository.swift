import Foundation

/// PostgREST-backed addresses. Reads `public.addresses`; RLS scopes rows to `auth.uid()`.
///
/// `upsert` (PostgREST upsert on PK `id`), `delete`, and `setPrimary` go direct — owner
/// INSERT/UPDATE/DELETE policies exist in migration 0009. The `addresses_one_primary_per_user`
/// partial-unique index means setting a primary must first clear any other primary for the user;
/// both `upsert` (when marking primary) and `setPrimary` do that.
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
        let userID = try await rest.currentUserID()
        // Clear any other primary first so the partial-unique index can't reject the upsert.
        if address.isPrimary {
            try await clearPrimary(userID: userID, except: address.id)
        }
        let body = AddressUpsert(
            id: address.id,
            userId: userID,
            label: address.label,
            line1: address.line1,
            line2: address.line2,
            city: address.city,
            state: address.state,
            pincode: address.pincode,
            isPrimary: address.isPrimary
        )
        try await rest.insert(into: "addresses", body, upsert: true)
    }

    func delete(id: UUID) async throws {
        try await rest.delete(
            from: "addresses",
            match: [("id", "eq.\(id.uuidString.lowercased())")]
        )
    }

    func setPrimary(id: UUID) async throws {
        let userID = try await rest.currentUserID()
        try await clearPrimary(userID: userID, except: id)
        try await rest.update(
            "addresses",
            set: PrimaryFlag(isPrimary: true),
            match: [("id", "eq.\(id.uuidString.lowercased())")]
        )
    }

    private func clearPrimary(userID: UUID, except id: UUID) async throws {
        try await rest.update(
            "addresses",
            set: PrimaryFlag(isPrimary: false),
            match: [
                ("user_id", "eq.\(userID.uuidString.lowercased())"),
                ("is_primary", "eq.true"),
                ("id", "neq.\(id.uuidString.lowercased())")
            ]
        )
    }

    /// Forces `line2` into the body (as `null` when cleared) so editing it away actually nulls
    /// the column; other columns are non-optional.
    private struct AddressUpsert: Encodable {
        let id: UUID
        let userId: UUID
        let label: String
        let line1: String
        let line2: String?
        let city: String
        let state: String
        let pincode: String
        let isPrimary: Bool

        enum CodingKeys: String, CodingKey {
            case id, userId, label, line1, line2, city, state, pincode, isPrimary
        }

        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(id, forKey: .id)
            try c.encode(userId, forKey: .userId)
            try c.encode(label, forKey: .label)
            try c.encode(line1, forKey: .line1)
            try c.encode(line2, forKey: .line2)
            try c.encode(city, forKey: .city)
            try c.encode(state, forKey: .state)
            try c.encode(pincode, forKey: .pincode)
            try c.encode(isPrimary, forKey: .isPrimary)
        }
    }

    private struct PrimaryFlag: Encodable { let isPrimary: Bool }
}
