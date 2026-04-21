import Foundation

actor MockPaymentsRepository: PaymentsRepositorying {
    private var receipts: [PaymentReceipt] = MockPaymentsRepository.seed()

    func history(filter: PaymentsFilter?) async throws -> [PaymentReceipt] {
        var result = receipts.sorted { $0.completedAt > $1.completedAt }
        guard let filter else { return result }

        if let start = filter.startDate { result = result.filter { $0.completedAt >= start } }
        if let end = filter.endDate { result = result.filter { $0.completedAt <= end } }
        if let kinds = filter.kinds, !kinds.isEmpty {
            result = result.filter { receipt in
                kinds.contains { kind in
                    switch (kind, receipt.kind) {
                    case (.upiSend, .upiSend), (.upiCollect, .upiCollect),
                         (.bankTransfer, .bankTransfer), (.billPayment, .billPayment),
                         (.recharge, .recharge), (.trainBooking, .trainBooking),
                         (.flightBooking, .flightBooking): return true
                    default: return false
                    }
                }
            }
        }
        if let suffix = filter.accountSuffix {
            result = result.filter { $0.sourceAccountSuffix == suffix }
        }
        return result
    }

    func saveReceipt(_ receipt: PaymentReceipt) async throws {
        receipts.append(receipt)
    }

    func resolveVPA(_ vpa: String) async throws -> String? {
        let knownVPAs: [String: String] = [
            "anita@okaxis": "Anita Sharma",
            "rahul@paytm": "Rahul Verma",
            "meera@upi": "Meera Krishnan",
            "vikram@ybl": "Vikram Singh",
            "neha@icici": "Neha Patel",
            "arjun@oksbi": "Arjun Nair"
        ]
        return knownVPAs[vpa.lowercased()]
    }

    func payViaUPI(intent: UPIPrefill, amount: Money, note: String?, sourceAccountID: UUID) async throws -> PaymentReceipt {
        let receipt = PaymentReceipt(
            id: UUID(),
            kind: .upiSend,
            amount: amount,
            counterpartyName: intent.payeeName ?? intent.vpa,
            referenceID: "UPI\(Int.random(in: 100000000...999999999))",
            note: note,
            completedAt: Date(),
            sourceAccountSuffix: "4821"
        )
        receipts.append(receipt)
        return receipt
    }

    func requestMoney(fromVPA: String, amount: Money, note: String?) async throws -> PaymentReceipt {
        let receipt = PaymentReceipt(
            id: UUID(),
            kind: .upiCollect,
            amount: amount,
            counterpartyName: fromVPA,
            referenceID: "REQ\(Int.random(in: 100000000...999999999))",
            note: note,
            completedAt: Date(),
            sourceAccountSuffix: "4821"
        )
        receipts.append(receipt)
        return receipt
    }

    func payBill(billID: UUID, amount: Money, sourceAccountID: UUID) async throws -> PaymentReceipt {
        let receipt = PaymentReceipt(
            id: UUID(),
            kind: .billPayment,
            amount: amount,
            counterpartyName: "Bill Payment",
            referenceID: "BILL\(Int.random(in: 100000000...999999999))",
            note: nil,
            completedAt: Date(),
            sourceAccountSuffix: "4821"
        )
        receipts.append(receipt)
        return receipt
    }

    func recharge(planID: UUID, phone: String, sourceAccountID: UUID) async throws -> PaymentReceipt {
        let receipt = PaymentReceipt(
            id: UUID(),
            kind: .recharge,
            amount: Money(amount: 299),
            counterpartyName: phone,
            referenceID: "RCH\(Int.random(in: 100000000...999999999))",
            note: "Prepaid Recharge",
            completedAt: Date(),
            sourceAccountSuffix: "4821"
        )
        receipts.append(receipt)
        return receipt
    }

    static func seed() -> [PaymentReceipt] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        func daysAgo(_ n: Int) -> Date { cal.date(byAdding: .day, value: -n, to: today) ?? today }

        return [
            PaymentReceipt(id: UUID(), kind: .trainBooking, amount: Money(amount: 1_850), counterpartyName: "Karnataka Express", referenceID: "PNR8291234", note: nil, completedAt: daysAgo(0), sourceAccountSuffix: "4821"),
            PaymentReceipt(id: UUID(), kind: .billPayment, amount: Money(amount: 1_240), counterpartyName: "BESCOM", referenceID: "BILL7621000", note: nil, completedAt: daysAgo(0), sourceAccountSuffix: "4821"),
            PaymentReceipt(id: UUID(), kind: .upiSend, amount: Money(amount: 300), counterpartyName: "Rohit Kumar", referenceID: "UPI918273645", note: "Dinner", completedAt: daysAgo(1), sourceAccountSuffix: "4821"),
            PaymentReceipt(id: UUID(), kind: .recharge, amount: Money(amount: 299), counterpartyName: "+91 98765 43210", referenceID: "RCH019283745", note: "Jio prepaid", completedAt: daysAgo(3), sourceAccountSuffix: "4821"),
            PaymentReceipt(id: UUID(), kind: .upiSend, amount: Money(amount: 650), counterpartyName: "Meera Krishnan", referenceID: "UPI112233445", note: "Groceries split", completedAt: daysAgo(5), sourceAccountSuffix: "4821"),
            PaymentReceipt(id: UUID(), kind: .flightBooking, amount: Money(amount: 4_899), counterpartyName: "IndiGo 6E 123", referenceID: "FV87621", note: nil, completedAt: daysAgo(7), sourceAccountSuffix: "4821")
        ]
    }
}
