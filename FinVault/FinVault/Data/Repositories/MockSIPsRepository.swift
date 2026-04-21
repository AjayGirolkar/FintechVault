import Foundation

actor MockSIPsRepository: SIPsRepositorying {
    private var sips: [SIP]

    init(sips: [SIP] = MockSIPsRepository.seed()) {
        self.sips = sips
    }

    func fetchAll() async throws -> [SIP] {
        try await Task.sleep(for: .milliseconds(200))
        return sips
    }

    func fetchDetail(sipID: UUID) async throws -> SIP {
        guard let sip = sips.first(where: { $0.id == sipID }) else {
            throw VaultError.validation(.unknown)
        }
        return sip
    }

    func updateStatus(_ status: SIP.Status, sipID: UUID) async throws -> SIP {
        guard let idx = sips.firstIndex(where: { $0.id == sipID }) else {
            throw VaultError.validation(.unknown)
        }
        let old = sips[idx]
        let updated = SIP(
            id: old.id, fundName: old.fundName, monthlyAmount: old.monthlyAmount,
            status: status, startDate: old.startDate,
            nextInstallmentDate: status.isActive ? old.nextInstallmentDate : nil,
            totalInstallments: old.totalInstallments, completedInstallments: old.completedInstallments,
            linkedHoldingID: old.linkedHoldingID
        )
        sips[idx] = updated
        return updated
    }

    static func seed() -> [SIP] {
        let calendar = Calendar.current
        let now = Date()
        return [
            SIP(id: WealthFixtureIDs.sip1, fundName: "PPFAS Flexi Cap",
                monthlyAmount: Money(amount: 5000),
                status: .active,
                startDate: calendar.date(byAdding: .month, value: -18, to: now) ?? now,
                nextInstallmentDate: calendar.date(byAdding: .day, value: 12, to: now),
                totalInstallments: 24, completedInstallments: 18,
                linkedHoldingID: WealthFixtureIDs.ppfas),
            SIP(id: WealthFixtureIDs.sip2, fundName: "HDFC Nifty 50 Index",
                monthlyAmount: Money(amount: 3000),
                status: .active,
                startDate: calendar.date(byAdding: .month, value: -12, to: now) ?? now,
                nextInstallmentDate: calendar.date(byAdding: .day, value: 8, to: now),
                totalInstallments: 36, completedInstallments: 12,
                linkedHoldingID: WealthFixtureIDs.hdfcIndex),
            SIP(id: WealthFixtureIDs.sip3, fundName: "Mirae Emerging Bluechip",
                monthlyAmount: Money(amount: 2000),
                status: .paused,
                startDate: calendar.date(byAdding: .month, value: -6, to: now) ?? now,
                nextInstallmentDate: nil,
                totalInstallments: 24, completedInstallments: 6,
                linkedHoldingID: WealthFixtureIDs.mirae),
        ]
    }
}

private extension SIP.Status {
    var isActive: Bool { if case .active = self { return true }; return false }
}
