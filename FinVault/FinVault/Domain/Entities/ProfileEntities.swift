import Foundation

struct UserProfile: Identifiable, Sendable, Hashable {
    let id: UUID
    var fullName: String
    var displayName: String
    var dateOfBirth: Date
    var email: String
    var phone: String
    var primaryUPIID: String
    var pan: MaskedIdentifier
    var aadhaar: MaskedIdentifier
    var kycStatus: KYCStatus
}

struct MaskedIdentifier: Sendable, Hashable {
    let masked: String
    let plaintext: String
}

enum KYCStatus: String, Codable, CaseIterable, Sendable {
    case full
    case minimum
    case pending
    case rejected

    var displayTitle: String {
        switch self {
        case .full:     return "Full KYC"
        case .minimum:  return "Minimum KYC"
        case .pending:  return "Pending"
        case .rejected: return "Rejected"
        }
    }
}

struct Address: Identifiable, Sendable, Hashable {
    let id: UUID
    var label: String
    var line1: String
    var line2: String?
    var city: String
    var state: String
    var pincode: String
    var isPrimary: Bool
}

enum AppTheme: String, Codable, CaseIterable, Sendable {
    case system
    case light
    case dark

    var displayTitle: String {
        switch self {
        case .system: return "System"
        case .light:  return "Light"
        case .dark:   return "Dark"
        }
    }
}

enum LockTimer: Int, Codable, CaseIterable, Sendable {
    case seconds15 = 15
    case seconds30 = 30
    case seconds60 = 60
    case never = 0

    var displayTitle: String {
        switch self {
        case .seconds15: return "15 seconds"
        case .seconds30: return "30 seconds"
        case .seconds60: return "60 seconds"
        case .never:     return "Never"
        }
    }
}

struct NotificationPreferences: Sendable, Hashable {
    var transactionAlerts: Bool
    var promotionalOffers: Bool
    var securityAlerts: Bool
    var billReminders: Bool
}

struct PaymentPreferences: Sendable, Hashable {
    var defaultUPIID: String
    var perTransactionLimit: Money
    var dailyLimit: Money
    var largeAmountOTPThreshold: Money
}

struct SupportTicket: Identifiable, Sendable, Hashable {
    let id: UUID
    let createdAt: Date
    let subject: String
    let description: String
    var status: TicketStatus

    enum TicketStatus: String, Codable, Sendable {
        case open
        case inProgress
        case resolved
        case closed
    }
}

enum SensitiveField: Sendable, Hashable {
    case pan
    case aadhaar
}
