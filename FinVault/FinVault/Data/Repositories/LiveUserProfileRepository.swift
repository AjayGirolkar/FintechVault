import Foundation

/// PostgREST-backed profile. Reads `public.profiles` (PK = auth.users.id, RLS `auth.uid() = id`)
/// and `public.payment_preferences`.
///
/// Writes + support tickets stay stubbed: `support_tickets` has no table yet, and updates/
/// deletes need `SupabaseREST` write methods. See `BACKEND_TODO.md` § Data layer migration.
struct LiveUserProfileRepository: UserProfileRepositorying {
    private let rest: SupabaseREST

    init(rest: SupabaseREST) {
        self.rest = rest
    }

    private struct ProfileRow: Decodable {
        let id: UUID
        let fullName: String
        let displayName: String
        let dateOfBirth: String  // bare `date` column — parsed manually (decoder is .iso8601)
        let email: String
        let phone: String
        let primaryUpiId: String
        let panMasked: String
        let aadhaarMasked: String
        let kycStatus: String
    }

    private struct PaymentPrefsRow: Decodable {
        let defaultUpiId: String
        let perTransactionLimitMinor: Int
        let dailyLimitMinor: Int
        let largeAmountOtpThresholdMinor: Int
        let currency: String
    }

    func fetchProfile() async throws -> UserProfile {
        let rows: [ProfileRow] = try await rest.select(from: "profiles", query: [("select", "*")])
        guard let row = rows.first else { throw NetworkError.invalidURL }
        guard let kyc = KYCStatus(rawValue: row.kycStatus) else { throw NetworkError.invalidURL }
        return UserProfile(
            id: row.id,
            fullName: row.fullName,
            displayName: row.displayName,
            dateOfBirth: DateOnly.parse(row.dateOfBirth) ?? Date(),
            email: row.email,
            phone: row.phone,
            primaryUPIID: row.primaryUpiId,
            // Plaintext PAN/Aadhaar never leaves the server — only masked form on the row.
            pan: MaskedIdentifier(masked: row.panMasked, plaintext: ""),
            aadhaar: MaskedIdentifier(masked: row.aadhaarMasked, plaintext: ""),
            kycStatus: kyc
        )
    }

    func fetchPaymentPreferences() async throws -> PaymentPreferences {
        let rows: [PaymentPrefsRow] = try await rest.select(
            from: "payment_preferences", query: [("select", "*")]
        )
        guard let row = rows.first else {
            // No customised limits yet → mirror the 0001 migration column defaults.
            return PaymentPreferences(
                defaultUPIID: "",
                perTransactionLimit: Money(amount: 100_000),
                dailyLimit: Money(amount: 500_000),
                largeAmountOTPThreshold: Money(amount: 10_000)
            )
        }
        return PaymentPreferences(
            defaultUPIID: row.defaultUpiId,
            perTransactionLimit: Money(amount: Decimal(row.perTransactionLimitMinor) / 100, currencyCode: row.currency),
            dailyLimit: Money(amount: Decimal(row.dailyLimitMinor) / 100, currencyCode: row.currency),
            largeAmountOTPThreshold: Money(amount: Decimal(row.largeAmountOtpThresholdMinor) / 100, currencyCode: row.currency)
        )
    }

    func updateProfile(_ profile: UserProfile) async throws {
        throw NetworkError.invalidURL  // TODO: SupabaseREST.update — next session
    }

    func updatePaymentPreferences(_ preferences: PaymentPreferences) async throws {
        throw NetworkError.invalidURL  // TODO: SupabaseREST.upsert payment_preferences — next session
    }

    func fetchSupportTickets() async throws -> [SupportTicket] {
        []  // No support_tickets table in schema yet.
    }

    func saveSupportTicket(_ ticket: SupportTicket) async throws {
        throw NetworkError.invalidURL  // TODO: add support_tickets table + insert — next session
    }

    func deleteAllData() async throws {
        throw NetworkError.invalidURL  // TODO: Edge Function `delete-account` (S12). Stub.
    }
}
