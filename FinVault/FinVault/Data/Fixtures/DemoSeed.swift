import Foundation

enum DemoSeed {
    static let checkingID   = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
    static let savingsID    = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
    static let investmentID = UUID(uuidString: "33333333-3333-3333-3333-333333333333")!

    static func make() -> SecureStoreSeed {
        let accounts: [Account] = [
            Account(
                id: checkingID, kind: .checking,
                displayName: "Everyday Checking",
                accountNumberSuffix: "4821",
                balance: Money(amount: 6_482.19)
            ),
            Account(
                id: savingsID, kind: .savings,
                displayName: "High-Yield Savings",
                accountNumberSuffix: "9173",
                balance: Money(amount: 24_150.00)
            ),
            Account(
                id: investmentID, kind: .investment,
                displayName: "Brokerage",
                accountNumberSuffix: "5512",
                balance: Money(amount: 92_305.44)
            )
        ]

        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.startOfDay(for: Date())

        func series(start: Double, drift: Double, wobble: Double) -> [BalancePoint] {
            (0..<30).map { offset in
                let date = calendar.date(byAdding: .day, value: -29 + offset, to: today) ?? today
                let progress = Double(offset) / 29.0
                let sine = sin(progress * .pi * 2.5) * wobble
                let value = start + drift * progress + sine
                return BalancePoint(date: date, balance: Money(amount: Decimal(value)))
            }
        }

        let history: [UUID: [BalancePoint]] = [
            checkingID:   series(start: 5_900, drift: 600,  wobble: 180),
            savingsID:    series(start: 23_100, drift: 1_100, wobble: 250),
            investmentID: series(start: 88_000, drift: 4_600, wobble: 1_800)
        ]

        let merchants = [
            ("Blue Bottle Coffee", "Morning flat white"),
            ("Whole Foods", nil),
            ("Lyft", "Ride to office"),
            ("Apple", "iCloud+"),
            ("Kindle Books", nil),
            ("Trader Joe's", "Groceries"),
            ("Uber Eats", nil),
            ("GitHub", "Pro subscription"),
            ("Delta Air Lines", "SFO → JFK"),
            ("Netflix", nil),
            ("PG&E", "Utility"),
            ("Figma", "Design seat")
        ]

        func txns(for accountID: UUID, debits: Int, credits: Int) -> [Transaction] {
            var items: [Transaction] = []
            for offset in 0..<debits {
                let spec = merchants[offset % merchants.count]
                let date = calendar.date(byAdding: .day, value: -offset, to: today) ?? today
                let amount = Decimal(Double.random(in: 8...240))
                items.append(Transaction(
                    id: UUID(), accountID: accountID, date: date,
                    merchant: spec.0, memo: spec.1,
                    amount: Money(amount: amount), direction: .debit
                ))
            }
            for offset in 0..<credits {
                let date = calendar.date(byAdding: .day, value: -(offset * 3 + 2), to: today) ?? today
                items.append(Transaction(
                    id: UUID(), accountID: accountID, date: date,
                    merchant: "Employer Payroll", memo: "Salary",
                    amount: Money(amount: 3_200), direction: .credit
                ))
            }
            return items.sorted { $0.date > $1.date }
        }

        let transactions: [UUID: [Transaction]] = [
            checkingID:   txns(for: checkingID,   debits: 18, credits: 2),
            savingsID:    txns(for: savingsID,    debits: 3,  credits: 3),
            investmentID: txns(for: investmentID, debits: 2,  credits: 4)
        ]

        return SecureStoreSeed(
            accounts: accounts,
            transactions: transactions,
            balanceHistory: history
        )
    }
}
