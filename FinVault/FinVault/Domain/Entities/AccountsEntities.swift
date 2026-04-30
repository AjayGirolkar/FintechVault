import Foundation

struct CreditCard: Identifiable, Hashable, Codable, Sendable {
    enum Network: String, Codable, Sendable {
        case visa, mastercard, rupay, amex
    }
    enum GradientHint: String, Codable, Sendable {
        case teal, cobalt, graphite, rose
    }

    let id: UUID
    let issuer: String
    let productName: String
    let lastFour: String
    let expiryMonth: Int
    let expiryYear: Int
    let network: Network
    let gradientHint: GradientHint
    let outstanding: Money
    let availableCredit: Money
    let creditLimit: Money
    let minimumDue: Money
    let totalDue: Money
    let dueDate: Date
    let rewardPoints: Int
}

struct CardDetail: Sendable {
    let card: CreditCard
    let recentTransactions: [Transaction]
}

struct Statement: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    let ownerID: UUID
    let ownerName: String
    let periodStart: Date
    let periodEnd: Date
    let closingBalance: Money
    let isPDFAvailable: Bool
}

struct AutopayMandate: Identifiable, Hashable, Codable, Sendable {
    enum Frequency: String, CaseIterable, Codable, Sendable {
        case monthly, quarterly, annually

        var displayName: String {
            switch self {
            case .monthly:   return "Monthly"
            case .quarterly: return "Quarterly"
            case .annually:  return "Annually"
            }
        }
    }

    enum Status: String, Codable, Sendable {
        case active, revoked
    }

    let id: UUID
    let billID: UUID
    let billerName: String
    let billerIcon: String
    let maxAmount: Money
    let frequency: Frequency
    let startDate: Date
    let endDate: Date?
    let status: Status
    let createdAt: Date
}

struct AccountsOverview: Sendable, Equatable {
    let accounts: [Account]
    let creditCards: [CreditCard]
    let savedBills: [SavedBill]
    let mandatesCount: Int
}

struct NewMandateRequest: Sendable, Encodable {
    let billID: UUID
    let billerName: String
    let billerIcon: String
    let maxAmount: Money
    let frequency: AutopayMandate.Frequency
    let startDate: Date
    let endDate: Date?
}
