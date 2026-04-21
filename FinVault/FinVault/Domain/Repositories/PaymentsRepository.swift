import Foundation

protocol PaymentsRepositorying: Sendable {
    func history(filter: PaymentsFilter?) async throws -> [PaymentReceipt]
    func saveReceipt(_ receipt: PaymentReceipt) async throws
    func resolveVPA(_ vpa: String) async throws -> String?
    func payViaUPI(intent: UPIPrefill, amount: Money, note: String?, sourceAccountID: UUID) async throws -> PaymentReceipt
    func requestMoney(fromVPA: String, amount: Money, note: String?) async throws -> PaymentReceipt
    func payBill(billID: UUID, amount: Money, sourceAccountID: UUID) async throws -> PaymentReceipt
    func recharge(planID: UUID, phone: String, sourceAccountID: UUID) async throws -> PaymentReceipt
}

struct PaymentsFilter: Sendable, Hashable {
    enum Kind: Sendable, Hashable {
        case upiSend, upiCollect, bankTransfer, billPayment, recharge, trainBooking, flightBooking
    }

    let startDate: Date?
    let endDate: Date?
    let kinds: [Kind]?
    let accountSuffix: String?

    init(startDate: Date? = nil, endDate: Date? = nil, kinds: [Kind]? = nil, accountSuffix: String? = nil) {
        self.startDate = startDate
        self.endDate = endDate
        self.kinds = kinds
        self.accountSuffix = accountSuffix
    }
}
