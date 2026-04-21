import Foundation

actor MockMandatesRepository: MandatesRepositorying {
    private var mandates: [AutopayMandate]

    init() {
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.startOfDay(for: Date())
        func months(_ n: Int) -> Date {
            calendar.date(byAdding: .month, value: n, to: today) ?? today
        }

        let bill1ID = UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1")!
        let bill2ID = UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2")!

        self.mandates = [
            AutopayMandate(
                id: UUID(uuidString: "dddddddd-dddd-dddd-dddd-dddddddddd01")!,
                billID: bill1ID,
                billerName: "BESCOM",
                billerIcon: "bolt.fill",
                maxAmount: Money(amount: 2_000),
                frequency: .monthly,
                startDate: months(-3),
                endDate: nil,
                status: .active,
                createdAt: months(-3)
            ),
            AutopayMandate(
                id: UUID(uuidString: "dddddddd-dddd-dddd-dddd-dddddddddd02")!,
                billID: bill2ID,
                billerName: "Airtel",
                billerIcon: "antenna.radiowaves.left.and.right",
                maxAmount: Money(amount: 800),
                frequency: .monthly,
                startDate: months(-6),
                endDate: months(6),
                status: .active,
                createdAt: months(-6)
            )
        ]
    }

    func fetchAll() async throws -> [AutopayMandate] {
        mandates
    }

    func fetchDetail(id: UUID) async throws -> AutopayMandate? {
        mandates.first { $0.id == id }
    }

    func create(_ request: NewMandateRequest) async throws -> AutopayMandate {
        let mandate = AutopayMandate(
            id: UUID(),
            billID: request.billID,
            billerName: request.billerName,
            billerIcon: request.billerIcon,
            maxAmount: request.maxAmount,
            frequency: request.frequency,
            startDate: request.startDate,
            endDate: request.endDate,
            status: .active,
            createdAt: Date()
        )
        mandates.append(mandate)
        return mandate
    }

    func revoke(id: UUID) async throws {
        guard let index = mandates.firstIndex(where: { $0.id == id }) else {
            throw VaultError.accounts(.mandateNotFound)
        }
        let old = mandates[index]
        mandates[index] = AutopayMandate(
            id: old.id, billID: old.billID,
            billerName: old.billerName, billerIcon: old.billerIcon,
            maxAmount: old.maxAmount, frequency: old.frequency,
            startDate: old.startDate, endDate: old.endDate,
            status: .revoked, createdAt: old.createdAt
        )
    }
}
