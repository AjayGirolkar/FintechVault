import Foundation

struct MockOperatorsRepository: OperatorsRepositorying {
    func allOperators() async throws -> [MobileOperator] { Self.operators }

    func detectOperator(for phone: String) async throws -> MobileOperator? {
        let digits = phone.filter { $0.isNumber }
        let prefix4 = String(digits.prefix(4))
        let prefix3 = String(digits.prefix(3))
        if let match = Self.operators.first(where: { $0.prefixes.contains(prefix4) || $0.prefixes.contains(prefix3) }) {
            return match
        }
        // Fallback: any 10-digit number gets Jio (dev/demo mode)
        return digits.count == 10 ? Self.operators.first : nil
    }

    func plans(for operatorID: UUID) async throws -> [RechargePlan] {
        Self.plans.filter { $0.operatorID == operatorID }
    }

    static let jioID    = UUID(uuidString: "op000001-0000-0000-0000-000000000001") ?? UUID()
    static let airtelID = UUID(uuidString: "op000001-0000-0000-0000-000000000002") ?? UUID()
    static let viID     = UUID(uuidString: "op000001-0000-0000-0000-000000000003") ?? UUID()
    static let bsnlID   = UUID(uuidString: "op000001-0000-0000-0000-000000000004") ?? UUID()

    static let operators: [MobileOperator] = [
        MobileOperator(id: jioID,    name: "Jio",    icon: "j.circle.fill", prefixes: ["7000","7001","8000","9000","6000","7700","8900"]),
        MobileOperator(id: airtelID, name: "Airtel", icon: "a.circle.fill", prefixes: ["9810","9811","9820","7210","8700","9900","9999"]),
        MobileOperator(id: viID,     name: "Vi",     icon: "v.circle.fill", prefixes: ["9820","9870","8800","8801","7021","9811"]),
        MobileOperator(id: bsnlID,   name: "BSNL",   icon: "b.circle.fill", prefixes: ["9415","9416","9450","7317","8004"])
    ]

    static let plans: [RechargePlan] = [
        // Jio plans
        RechargePlan(id: UUID(), operatorID: jioID, category: .popular, amount: Money(amount: 199), validity: 28, description: "1.5 GB/day · Unlimited calls · 100 SMS/day", dataPerDay: "1.5 GB", callBenefit: "Unlimited", smsBenefit: "100/day"),
        RechargePlan(id: UUID(), operatorID: jioID, category: .popular, amount: Money(amount: 299), validity: 28, description: "2 GB/day · Unlimited calls · 100 SMS/day", dataPerDay: "2 GB", callBenefit: "Unlimited", smsBenefit: "100/day"),
        RechargePlan(id: UUID(), operatorID: jioID, category: .popular, amount: Money(amount: 479), validity: 56, description: "2 GB/day · Unlimited calls · 100 SMS/day", dataPerDay: "2 GB", callBenefit: "Unlimited", smsBenefit: "100/day"),
        RechargePlan(id: UUID(), operatorID: jioID, category: .data, amount: Money(amount: 61), validity: 14, description: "6 GB data add-on", dataPerDay: nil, callBenefit: nil, smsBenefit: nil),
        RechargePlan(id: UUID(), operatorID: jioID, category: .unlimited, amount: Money(amount: 999), validity: 84, description: "2 GB/day · Unlimited calls + OTT apps", dataPerDay: "2 GB", callBenefit: "Unlimited", smsBenefit: "100/day"),
        RechargePlan(id: UUID(), operatorID: jioID, category: .talktime, amount: Money(amount: 10), validity: 0, description: "₹10 talktime", dataPerDay: nil, callBenefit: nil, smsBenefit: nil),
        // Airtel plans
        RechargePlan(id: UUID(), operatorID: airtelID, category: .popular, amount: Money(amount: 239), validity: 28, description: "1.5 GB/day · Unlimited calls · 100 SMS/day", dataPerDay: "1.5 GB", callBenefit: "Unlimited", smsBenefit: "100/day"),
        RechargePlan(id: UUID(), operatorID: airtelID, category: .popular, amount: Money(amount: 359), validity: 28, description: "2 GB/day · Unlimited calls · 100 SMS/day", dataPerDay: "2 GB", callBenefit: "Unlimited", smsBenefit: "100/day"),
        RechargePlan(id: UUID(), operatorID: airtelID, category: .unlimited, amount: Money(amount: 1199), validity: 84, description: "2 GB/day · Unlimited calls + Airtel Thanks", dataPerDay: "2 GB", callBenefit: "Unlimited", smsBenefit: "100/day"),
        // Vi plans
        RechargePlan(id: UUID(), operatorID: viID, category: .popular, amount: Money(amount: 209), validity: 28, description: "1.5 GB/day · Unlimited calls", dataPerDay: "1.5 GB", callBenefit: "Unlimited", smsBenefit: "100/day"),
        RechargePlan(id: UUID(), operatorID: viID, category: .popular, amount: Money(amount: 319), validity: 28, description: "2 GB/day · Unlimited calls", dataPerDay: "2 GB", callBenefit: "Unlimited", smsBenefit: "100/day"),
        // BSNL plans
        RechargePlan(id: UUID(), operatorID: bsnlID, category: .popular, amount: Money(amount: 107), validity: 30, description: "2 GB/day · Unlimited calls", dataPerDay: "2 GB", callBenefit: "Unlimited", smsBenefit: "100/day"),
        RechargePlan(id: UUID(), operatorID: bsnlID, category: .talktime, amount: Money(amount: 22), validity: 0, description: "₹22 talktime", dataPerDay: nil, callBenefit: nil, smsBenefit: nil)
    ]
}
