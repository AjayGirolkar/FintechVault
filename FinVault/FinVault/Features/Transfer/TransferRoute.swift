import Foundation

enum TransferRoute: Hashable {
    case form
    case otp
    case confirm
    case success(TransferReceipt)
}

extension TransferReceipt: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(transactionID)
    }

    public static func == (lhs: TransferReceipt, rhs: TransferReceipt) -> Bool {
        lhs.transactionID == rhs.transactionID
    }
}
