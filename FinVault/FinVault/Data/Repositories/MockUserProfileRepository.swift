import Foundation

final class MockUserProfileRepository: UserProfileRepositorying {
    private var profile: UserProfile = MockUserProfileRepository.seedProfile()
    private var paymentPreferences: PaymentPreferences = MockUserProfileRepository.seedPaymentPreferences()
    private var supportTickets: [SupportTicket] = []

    static func seedProfile() -> UserProfile {
        UserProfile(
            id: UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa") ?? UUID(),
            fullName: "Ajay Girolkar",
            displayName: "Ajay",
            dateOfBirth: {
                var comps = DateComponents()
                comps.year = 1997; comps.month = 8; comps.day = 14
                return Calendar.current.date(from: comps) ?? Date()
            }(),
            email: "ajay@example.com",
            phone: "+91 98765 43210",
            primaryUPIID: "ajay@okhdfcbank",
            pan: MaskedIdentifier(masked: "•••••1234F", plaintext: "ABCDE1234F"),
            aadhaar: MaskedIdentifier(masked: "•••• •••• 5678", plaintext: "1234 5678 9012"),
            kycStatus: .full
        )
    }

    static func seedPaymentPreferences() -> PaymentPreferences {
        PaymentPreferences(
            defaultUPIID: "ajay@okhdfcbank",
            perTransactionLimit: Money(amount: 100_000),
            dailyLimit: Money(amount: 200_000),
            largeAmountOTPThreshold: Money(amount: 10_000)
        )
    }

    func fetchProfile() async throws -> UserProfile { profile }

    func updateProfile(_ profile: UserProfile) async throws {
        self.profile = profile
    }

    func fetchPaymentPreferences() async throws -> PaymentPreferences { paymentPreferences }

    func updatePaymentPreferences(_ preferences: PaymentPreferences) async throws {
        self.paymentPreferences = preferences
    }

    func fetchSupportTickets() async throws -> [SupportTicket] { supportTickets }

    func saveSupportTicket(_ ticket: SupportTicket) async throws {
        supportTickets.append(ticket)
    }

    func deleteAllData() async throws {
        profile = UserProfile(
            id: profile.id, fullName: "", displayName: "",
            dateOfBirth: Date(), email: "", phone: "",
            primaryUPIID: "", pan: MaskedIdentifier(masked: "•••••", plaintext: ""),
            aadhaar: MaskedIdentifier(masked: "•••• •••• ••••", plaintext: ""),
            kycStatus: .pending
        )
        supportTickets = []
    }
}
