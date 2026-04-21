import Foundation

protocol UserProfileRepositorying: Sendable {
    func fetchProfile() async throws -> UserProfile
    func updateProfile(_ profile: UserProfile) async throws
    func fetchPaymentPreferences() async throws -> PaymentPreferences
    func updatePaymentPreferences(_ preferences: PaymentPreferences) async throws
    func fetchSupportTickets() async throws -> [SupportTicket]
    func saveSupportTicket(_ ticket: SupportTicket) async throws
    func deleteAllData() async throws
}
