import Foundation

struct MockBillersRepository: BillersRepositorying {
    func savedBills() async throws -> [SavedBill] {
        let today = Calendar.current.startOfDay(for: Date())
        func days(_ n: Int) -> Date { Calendar.current.date(byAdding: .day, value: n, to: today) ?? today }

        return [
            SavedBill(id: UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1")!, billerName: "BESCOM", nickname: "Electricity", dueDate: days(2), amountDue: Money(amount: 1_240)),
            SavedBill(id: UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2")!, billerName: "Airtel", nickname: "Mobile", dueDate: days(5), amountDue: Money(amount: 399)),
            SavedBill(id: UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa3")!, billerName: "BWSSB", nickname: "Water", dueDate: days(9), amountDue: Money(amount: 580))
        ]
    }

    func billers(in category: Biller.Category) async throws -> [Biller] {
        Self.allBillers.filter { $0.category == category }
    }

    func fetchBill(billerID: UUID, consumerNumber: String) async throws -> BillFetchResult {
        guard let biller = Self.allBillers.first(where: { $0.id == billerID }) else {
            throw VaultError.bill(.billNotFound)
        }
        return BillFetchResult(
            billerID: billerID,
            billerName: biller.name,
            consumerNumber: consumerNumber,
            amount: Money(amount: 1_240),
            dueDate: Calendar.current.date(byAdding: .day, value: 5, to: Date()) ?? Date(),
            isAmountEditable: false,
            billID: UUID()
        )
    }

    static let allBillers: [Biller] = [
        Biller(id: UUID(uuidString: "b0000001-0000-0000-0000-000000000001")!, name: "BESCOM", category: .electricity, icon: "bolt.fill", regions: ["Karnataka"], requiresConsumerNumber: true, consumerNumberLabel: "RR Number"),
        Biller(id: UUID(uuidString: "b0000001-0000-0000-0000-000000000002")!, name: "MSEDCL", category: .electricity, icon: "bolt.fill", regions: ["Maharashtra"], requiresConsumerNumber: true, consumerNumberLabel: "Consumer Number"),
        Biller(id: UUID(uuidString: "b0000001-0000-0000-0000-000000000003")!, name: "TATA Sky", category: .dth, icon: "tv.fill", regions: [], requiresConsumerNumber: true, consumerNumberLabel: "Subscriber ID"),
        Biller(id: UUID(uuidString: "b0000001-0000-0000-0000-000000000004")!, name: "Dish TV", category: .dth, icon: "tv.fill", regions: [], requiresConsumerNumber: true, consumerNumberLabel: "Subscriber ID"),
        Biller(id: UUID(uuidString: "b0000001-0000-0000-0000-000000000005")!, name: "BWSSB", category: .water, icon: "drop.fill", regions: ["Karnataka"], requiresConsumerNumber: true, consumerNumberLabel: "Account Number"),
        Biller(id: UUID(uuidString: "b0000001-0000-0000-0000-000000000006")!, name: "Mahanagar Gas", category: .gas, icon: "flame.fill", regions: ["Maharashtra"], requiresConsumerNumber: true, consumerNumberLabel: "BP Number"),
        Biller(id: UUID(uuidString: "b0000001-0000-0000-0000-000000000007")!, name: "Airtel Postpaid", category: .postpaid, icon: "phone.fill", regions: [], requiresConsumerNumber: true, consumerNumberLabel: "Mobile Number"),
        Biller(id: UUID(uuidString: "b0000001-0000-0000-0000-000000000008")!, name: "Jio Postpaid", category: .postpaid, icon: "phone.fill", regions: [], requiresConsumerNumber: true, consumerNumberLabel: "Mobile Number"),
        Biller(id: UUID(uuidString: "b0000001-0000-0000-0000-000000000009")!, name: "ACT Fibernet", category: .broadband, icon: "wifi", regions: ["Bangalore", "Hyderabad"], requiresConsumerNumber: true, consumerNumberLabel: "Account ID"),
        Biller(id: UUID(uuidString: "b0000001-0000-0000-0000-00000000000a")!, name: "HDFC Credit Card", category: .creditCard, icon: "creditcard.fill", regions: [], requiresConsumerNumber: true, consumerNumberLabel: "Card Number"),
        Biller(id: UUID(uuidString: "b0000001-0000-0000-0000-00000000000b")!, name: "LIC Premium", category: .insurance, icon: "shield.fill", regions: [], requiresConsumerNumber: true, consumerNumberLabel: "Policy Number"),
        Biller(id: UUID(uuidString: "b0000001-0000-0000-0000-00000000000c")!, name: "Netflix", category: .subscriptions, icon: "play.rectangle.fill", regions: [], requiresConsumerNumber: false, consumerNumberLabel: ""),
        Biller(id: UUID(uuidString: "b0000001-0000-0000-0000-00000000000d")!, name: "BBMP Property Tax", category: .municipalTax, icon: "building.columns.fill", regions: ["Karnataka"], requiresConsumerNumber: true, consumerNumberLabel: "Application Number")
    ]
}
