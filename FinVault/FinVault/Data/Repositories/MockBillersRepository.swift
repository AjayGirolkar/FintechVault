import Foundation

struct MockBillersRepository: BillersRepositorying {
    func savedBills() async throws -> [SavedBill] {
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.startOfDay(for: Date())
        func days(_ value: Int) -> Date {
            calendar.date(byAdding: .day, value: value, to: today) ?? today
        }

        return [
            SavedBill(
                id: UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1") ?? UUID(),
                billerName: "BESCOM",
                nickname: "Electricity",
                dueDate: days(2),
                amountDue: Money(amount: 1_240)
            ),
            SavedBill(
                id: UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2") ?? UUID(),
                billerName: "Airtel",
                nickname: "Mobile",
                dueDate: days(5),
                amountDue: Money(amount: 399)
            ),
            SavedBill(
                id: UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa3") ?? UUID(),
                billerName: "BWSSB",
                nickname: "Water",
                dueDate: days(9),
                amountDue: Money(amount: 580)
            )
        ]
    }
}

