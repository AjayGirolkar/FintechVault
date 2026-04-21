import Foundation

enum AssetClass: String, CaseIterable, Hashable, Codable, Sendable {
    case stocks       = "Stocks"
    case mutualFund   = "Mutual Funds"
    case nps          = "NPS"
    case epf          = "EPF"
    case fixedDeposit = "Fixed Deposits"
    case gold         = "Gold"
    case cash         = "Cash"

    var displayName: String { rawValue }

    var systemImage: String {
        switch self {
        case .stocks:       return "chart.line.uptrend.xyaxis"
        case .mutualFund:   return "chart.pie"
        case .nps:          return "building.columns"
        case .epf:          return "briefcase"
        case .fixedDeposit: return "lock.doc"
        case .gold:         return "circle.hexagonpath"
        case .cash:         return "banknote"
        }
    }
}

struct AssetClassSummary: Identifiable, Hashable, Sendable {
    let id: UUID
    let assetClass: AssetClass
    let currentValue: Money
    let investedValue: Money
    let dayDelta: Money
    let dayDeltaPercent: Double
    let allTimeDeltaPercent: Double
    let sparkline: [Double]
    var allocationPercent: Double
}

struct Holding: Identifiable, Hashable, Sendable {
    let id: UUID
    let assetClass: AssetClass
    let symbol: String
    let name: String
    let quantity: Double
    let quantityUnit: String
    let averageBuyPrice: Money
    let currentPrice: Money
    let currentValue: Money
    let investedValue: Money
    let dayDelta: Money
    let dayDeltaPercent: Double
}

struct PricePoint: Hashable, Sendable {
    let date: Date
    let price: Double
}

struct SIP: Identifiable, Hashable, Sendable {
    enum Status: Hashable, Sendable {
        case active
        case paused
        case cancelled(on: Date)

        var displayLabel: String {
            switch self {
            case .active:          return "Active"
            case .paused:          return "Paused"
            case .cancelled:       return "Cancelled"
            }
        }
    }

    let id: UUID
    let fundName: String
    let monthlyAmount: Money
    var status: Status
    let startDate: Date
    let nextInstallmentDate: Date?
    let totalInstallments: Int
    let completedInstallments: Int
    let linkedHoldingID: UUID?

    var isActive: Bool { if case .active = status { return true }; return false }
}

struct FinancialGoal: Identifiable, Hashable, Sendable {
    let id: UUID
    let icon: String
    var name: String
    var targetAmount: Money
    var currentAmount: Money
    var targetDate: Date
    var monthlyContribution: Money
    var linkedHoldingIDs: [UUID]

    var progressFraction: Double {
        guard targetAmount.amount > 0 else { return 0 }
        return min(1.0, NSDecimalNumber(decimal: currentAmount.amount).doubleValue /
                   NSDecimalNumber(decimal: targetAmount.amount).doubleValue)
    }

    var isOverdue: Bool { targetDate < Date() }
}

struct PortfolioSnapshot: Sendable {
    let netWorth: Money
    let netWorthDelta: Money
    let netWorthDeltaPercent: Double
    let allTimeDelta: Money
    let allTimeDeltaPercent: Double
    let netWorthHistory: [PricePoint]
    let assetClasses: [AssetClassSummary]
    let sips: [SIP]
    let goals: [FinancialGoal]

    var isEmpty: Bool {
        assetClasses.allSatisfy { $0.currentValue.amount == 0 }
    }
}

struct HoldingDetail: Sendable {
    let holding: Holding
    let priceHistory: [PricePoint]
    let linkedSIPs: [SIP]
}
