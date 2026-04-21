import Foundation

protocol ScanQRUseCasing: Sendable {
    func execute(rawPayload: String) async throws -> UPIPrefill
}

struct ScanQRUseCase: ScanQRUseCasing {
    private let maxAmount: Money = Money(amount: 100_000)

    func execute(rawPayload: String) async throws -> UPIPrefill {
        guard let components = URLComponents(string: rawPayload),
              components.scheme == "upi",
              let vpa = components.queryItems?.first(where: { $0.name == "pa" })?.value,
              isValidVPA(vpa)
        else {
            throw VaultError.payment(.invalidQRPayload)
        }

        let payeeName = components.queryItems?.first(where: { $0.name == "pn" })?.value
        let amountString = components.queryItems?.first(where: { $0.name == "am" })?.value
        let note = components.queryItems?.first(where: { $0.name == "tn" })?.value
        let txnRef = components.queryItems?.first(where: { $0.name == "tr" })?.value

        var parsedAmount: Money?
        if let amountString, let decimal = Decimal(string: amountString) {
            let amount = Money(amount: decimal)
            if amount > maxAmount {
                throw VaultError.payment(.qrAmountExceedsLimit)
            }
            parsedAmount = amount
        }

        return UPIPrefill(
            vpa: vpa,
            payeeName: payeeName,
            amount: parsedAmount,
            note: note,
            transactionRef: txnRef,
            issuedAt: nil
        )
    }

    private func isValidVPA(_ vpa: String) -> Bool {
        let parts = vpa.split(separator: "@")
        return parts.count == 2 && parts[0].count >= 2 && parts[1].count >= 2
    }
}
