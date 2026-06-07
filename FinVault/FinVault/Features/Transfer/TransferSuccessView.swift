import SwiftUI

struct TransferSuccessView: View {
    let receipt: TransferReceipt
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            ZStack {
                Circle()
                    .fill(FinColors.gain.opacity(0.15))
                    .frame(width: 96, height: 96)
                Image(systemName: "checkmark")
                    .font(.system(size: 42, weight: .bold))
                    .foregroundStyle(FinColors.gain)
            }
            Text("Transfer sent")
                .font(.system(.title, design: .rounded, weight: .bold))
            Text(receipt.request.amount.formatted())
                .font(.title2.weight(.semibold))
                .monospacedDigit()
                .accessibilityIdentifier("transfer.success.amount")
            Text("Reference: \(receipt.transactionID.uuidString.prefix(8))")
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
            Spacer()
            Button(action: onDone) {
                Text("Done")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .accessibilityIdentifier("transfer.success.done")
        }
        .padding(.horizontal, 16)
        .navigationTitle("Success")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .accessibilityIdentifier("transfer.success.view")
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        TransferSuccessView(receipt: PreviewFactory.transferReceipt, onDone: {})
    }
}
#endif
