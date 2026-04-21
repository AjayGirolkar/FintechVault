import Foundation

final class MockHoldingsRepository: HoldingsRepositorying, @unchecked Sendable {
    private var _sips: [SIP]

    init(sips: [SIP] = MockSIPsRepository.seed()) {
        self._sips = sips
    }

    func fetchHoldings(for assetClass: AssetClass) async throws -> [Holding] {
        try await Task.sleep(for: .milliseconds(300))
        return Self.allHoldings().filter { $0.assetClass == assetClass }
    }

    func fetchDetail(holdingID: UUID) async throws -> HoldingDetail {
        try await Task.sleep(for: .milliseconds(300))
        guard let holding = Self.allHoldings().first(where: { $0.id == holdingID }) else {
            throw VaultError.validation(.unknown)
        }
        let history = MockPortfolioRepository.priceHistory(
            base: NSDecimalNumber(decimal: holding.currentPrice.amount).doubleValue * 0.88,
            current: NSDecimalNumber(decimal: holding.currentPrice.amount).doubleValue,
            days: 90
        )
        let linked = _sips.filter { $0.linkedHoldingID == holdingID }
        return HoldingDetail(holding: holding, priceHistory: history, linkedSIPs: linked)
    }

    static func allHoldings() -> [Holding] {
        stocks() + mutualFunds() + npsHoldings() + epfHoldings() + fdHoldings() + goldHoldings() + cashHoldings()
    }

    static func stocks() -> [Holding] {
        [
            makeHolding(id: WealthFixtureIDs.reliance, assetClass: .stocks, symbol: "RELIANCE", name: "Reliance Industries",
                        qty: 25, unit: "shares", avgBuy: 2160, current: 2864, dayChangePct: 0.9),
            makeHolding(id: WealthFixtureIDs.tcs, assetClass: .stocks, symbol: "TCS", name: "Tata Consultancy Services",
                        qty: 18, unit: "shares", avgBuy: 3200, current: 3720, dayChangePct: -0.3),
            makeHolding(id: WealthFixtureIDs.infy, assetClass: .stocks, symbol: "INFY", name: "Infosys",
                        qty: 30, unit: "shares", avgBuy: 1400, current: 1522, dayChangePct: 0.5),
            makeHolding(id: WealthFixtureIDs.hdfc, assetClass: .stocks, symbol: "HDFCBANK", name: "HDFC Bank",
                        qty: 15, unit: "shares", avgBuy: 1600, current: 1678, dayChangePct: -0.1),
        ]
    }

    static func mutualFunds() -> [Holding] {
        [
            makeHolding(id: WealthFixtureIDs.ppfas, assetClass: .mutualFund, symbol: "PPFAS", name: "PPFAS Flexi Cap",
                        qty: 500, unit: "units", avgBuy: 22, current: 25.4, dayChangePct: 0.2),
            makeHolding(id: WealthFixtureIDs.hdfcIndex, assetClass: .mutualFund, symbol: "HDFC-INDEX", name: "HDFC Nifty 50 Index",
                        qty: 800, unit: "units", avgBuy: 17, current: 19.2, dayChangePct: -0.15),
            makeHolding(id: WealthFixtureIDs.mirae, assetClass: .mutualFund, symbol: "MIRAE-EB", name: "Mirae Emerging Bluechip",
                        qty: 200, unit: "units", avgBuy: 85, current: 96.5, dayChangePct: 0.3),
        ]
    }

    static func npsHoldings() -> [Holding] {
        [makeHolding(id: WealthFixtureIDs.nps, assetClass: .nps, symbol: "NPS-T1", name: "NPS Tier I — Equity",
                     qty: 1, unit: "account", avgBuy: 185000, current: 220000, dayChangePct: 0.05)]
    }

    static func epfHoldings() -> [Holding] {
        [makeHolding(id: WealthFixtureIDs.epf, assetClass: .epf, symbol: "EPF", name: "Employee Provident Fund",
                     qty: 1, unit: "account", avgBuy: 150000, current: 180000, dayChangePct: 0.0)]
    }

    static func fdHoldings() -> [Holding] {
        [
            makeHolding(id: WealthFixtureIDs.sbifd, assetClass: .fixedDeposit, symbol: "SBI-FD", name: "SBI Fixed Deposit (7.1%)",
                        qty: 1, unit: "deposit", avgBuy: 100000, current: 107100, dayChangePct: 0.0),
            makeHolding(id: WealthFixtureIDs.hdfcfd, assetClass: .fixedDeposit, symbol: "HDFC-FD", name: "HDFC FD (7.0%)",
                        qty: 1, unit: "deposit", avgBuy: 50000, current: 53500, dayChangePct: 0.0),
        ]
    }

    static func goldHoldings() -> [Holding] {
        [makeHolding(id: WealthFixtureIDs.gold, assetClass: .gold, symbol: "GOLD", name: "Digital Gold",
                     qty: 50, unit: "grams", avgBuy: 5800, current: 6200, dayChangePct: 0.15)]
    }

    static func cashHoldings() -> [Holding] {
        [makeHolding(id: WealthFixtureIDs.cash, assetClass: .cash, symbol: "CASH", name: "Savings & Cash",
                     qty: 1, unit: "account", avgBuy: 152350, current: 152350, dayChangePct: 0.0)]
    }

    private static func makeHolding(id: UUID, assetClass: AssetClass, symbol: String, name: String,
                                    qty: Double, unit: String, avgBuy: Double, current: Double,
                                    dayChangePct: Double) -> Holding {
        let currentVal = current * qty
        let investedVal = avgBuy * qty
        let dayDelta = currentVal * dayChangePct / 100
        return Holding(
            id: id, assetClass: assetClass, symbol: symbol, name: name,
            quantity: qty, quantityUnit: unit,
            averageBuyPrice: Money(amount: Decimal(avgBuy)),
            currentPrice: Money(amount: Decimal(current)),
            currentValue: Money(amount: Decimal(currentVal)),
            investedValue: Money(amount: Decimal(investedVal)),
            dayDelta: Money(amount: Decimal(dayDelta)),
            dayDeltaPercent: dayChangePct
        )
    }
}

enum WealthFixtureIDs {
    static let reliance  = UUID(uuidString: "11111111-0001-0000-0000-000000000001")!
    static let tcs       = UUID(uuidString: "11111111-0002-0000-0000-000000000001")!
    static let infy      = UUID(uuidString: "11111111-0003-0000-0000-000000000001")!
    static let hdfc      = UUID(uuidString: "11111111-0004-0000-0000-000000000001")!
    static let ppfas     = UUID(uuidString: "11111111-0005-0000-0000-000000000001")!
    static let hdfcIndex = UUID(uuidString: "11111111-0006-0000-0000-000000000001")!
    static let mirae     = UUID(uuidString: "11111111-0007-0000-0000-000000000001")!
    static let nps       = UUID(uuidString: "11111111-0008-0000-0000-000000000001")!
    static let epf       = UUID(uuidString: "11111111-0009-0000-0000-000000000001")!
    static let sbifd     = UUID(uuidString: "11111111-0010-0000-0000-000000000001")!
    static let hdfcfd    = UUID(uuidString: "11111111-0011-0000-0000-000000000001")!
    static let gold      = UUID(uuidString: "11111111-0012-0000-0000-000000000001")!
    static let cash      = UUID(uuidString: "11111111-0013-0000-0000-000000000001")!
    static let sip1      = UUID(uuidString: "22222222-0001-0000-0000-000000000001")!
    static let sip2      = UUID(uuidString: "22222222-0002-0000-0000-000000000001")!
    static let sip3      = UUID(uuidString: "22222222-0003-0000-0000-000000000001")!
    static let goal1     = UUID(uuidString: "33333333-0001-0000-0000-000000000001")!
    static let goal2     = UUID(uuidString: "33333333-0002-0000-0000-000000000001")!
}
