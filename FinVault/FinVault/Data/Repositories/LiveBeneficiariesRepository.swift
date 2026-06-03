import Foundation

/// PostgREST-backed beneficiaries. Reads `public.beneficiaries`; RLS scopes rows to `auth.uid()`.
/// No enums — direct column→property mapping via `convertFromSnakeCase`.
///
/// Writes (`add` INSERT / `update` PATCH / `remove` DELETE / `setFavourite` PATCH) go direct —
/// owner INSERT/UPDATE/DELETE policies exist in migration 0009. `update` sends nullable columns
/// explicitly (as `null` when cleared) so an edit that drops a VPA or bank actually clears it.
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
        let userID = try await rest.currentUserID()
        let body = BeneficiaryInsert(
            id: beneficiary.id,
            userId: userID,
            displayName: beneficiary.displayName,
            vpa: beneficiary.vpa,
            bankName: beneficiary.bankName,
            accountNumberSuffix: beneficiary.accountNumberSuffix,
            ifsc: beneficiary.ifsc,
            isFavourite: beneficiary.isFavourite
        )
        try await rest.insert(into: "beneficiaries", body)
    }

    func update(_ beneficiary: Beneficiary) async throws {
        try await rest.update(
            "beneficiaries",
            set: BeneficiaryUpdate(
                displayName: beneficiary.displayName,
                vpa: beneficiary.vpa,
                bankName: beneficiary.bankName,
                accountNumberSuffix: beneficiary.accountNumberSuffix,
                ifsc: beneficiary.ifsc,
                isFavourite: beneficiary.isFavourite
            ),
            match: [("id", "eq.\(beneficiary.id.uuidString.lowercased())")]
        )
    }

    func remove(id: UUID) async throws {
        try await rest.delete(
            from: "beneficiaries",
            match: [("id", "eq.\(id.uuidString.lowercased())")]
        )
    }

    func setFavourite(id: UUID, isFavourite: Bool) async throws {
        try await rest.update(
            "beneficiaries",
            set: FavouriteFlag(isFavourite: isFavourite),
            match: [("id", "eq.\(id.uuidString.lowercased())")]
        )
    }

    /// Insert omits unset nullables (DB defaults them to null) — fine for a fresh row.
    private struct BeneficiaryInsert: Encodable {
        let id: UUID
        let userId: UUID
        let displayName: String
        let vpa: String?
        let bankName: String?
        let accountNumberSuffix: String?
        let ifsc: String?
        let isFavourite: Bool
    }

    /// Update forces every nullable column into the body (as `null` when cleared) so an edit that
    /// removes a VPA or bank details actually nulls the column rather than leaving the stale value.
    private struct BeneficiaryUpdate: Encodable {
        let displayName: String
        let vpa: String?
        let bankName: String?
        let accountNumberSuffix: String?
        let ifsc: String?
        let isFavourite: Bool

        enum CodingKeys: String, CodingKey {
            case displayName, vpa, bankName, accountNumberSuffix, ifsc, isFavourite
        }

        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(displayName, forKey: .displayName)
            try c.encode(vpa, forKey: .vpa)
            try c.encode(bankName, forKey: .bankName)
            try c.encode(accountNumberSuffix, forKey: .accountNumberSuffix)
            try c.encode(ifsc, forKey: .ifsc)
            try c.encode(isFavourite, forKey: .isFavourite)
        }
    }

    private struct FavouriteFlag: Encodable { let isFavourite: Bool }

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
