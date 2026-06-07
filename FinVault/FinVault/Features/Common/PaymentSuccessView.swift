import SwiftUI

struct PaymentSuccessView: View {
    let receipt: PaymentReceipt
    let onDone: () -> Void

    @State private var didLand = false

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            successBadge
            Spacer().frame(height: 24)
            amountBlock
            Spacer().frame(height: 32)
            receiptCard
            Spacer()
            doneButton
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
        .navigationBarBackButtonHidden()
        .sensoryFeedback(.success, trigger: didLand)
        .onAppear { didLand = true }
    }

    private var successBadge: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 72))
                .foregroundStyle(FinColors.gain)
                .symbolEffect(.bounce, options: .speed(0.6))
            Text("Payment Successful")
                .font(.title2.bold())
        }
    }

    private var amountBlock: some View {
        VStack(spacing: 4) {
            Text(receipt.amount.formatted())
                .font(.system(size: 40, weight: .bold, design: .rounded))
            Text("paid to \(receipt.counterpartyName)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var receiptCard: some View {
        VStack(spacing: 0) {
            receiptRow("Reference", value: receipt.referenceID, monospaced: true)
            Divider().padding(.horizontal)
            receiptRow("Date", value: receipt.completedAt.formatted(.dateTime.day().month().year().hour().minute()))
            if let note = receipt.note {
                Divider().padding(.horizontal)
                receiptRow("Note", value: note)
            }
            Divider().padding(.horizontal)
            receiptRow("Account", value: "•••\(receipt.sourceAccountSuffix)")
        }
        .background(FinColors.surfaceElevated, in: RoundedRectangle(cornerRadius: 14))
    }

    @ViewBuilder
    private func receiptRow(_ label: String, value: String, monospaced: Bool = false) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(monospaced ? .caption.monospaced() : .subheadline)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .font(.subheadline)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var doneButton: some View {
        Button(action: onDone) {
            Text("Done")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
        }
        .buttonStyle(.borderedProminent)
    }
}

#Preview {
    PaymentSuccessView(receipt:  PaymentReceipt(id: UUID(), kind: .trainBooking, amount: Money(amount: 1_850), counterpartyName: "Karnataka Express", referenceID: "PNR8291234", note: nil, completedAt: Date.now, sourceAccountSuffix: "4821"), onDone: {})
}
