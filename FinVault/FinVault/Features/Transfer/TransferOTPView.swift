import SwiftUI

struct TransferOTPView: View {
    @Bindable var viewModel: TransferOTPViewModel

    var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 8) {
                Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                    .font(.system(size: 56))
                    .foregroundStyle(.tint)
                Text("Verify it's you")
                    .font(.system(.title2, design: .rounded, weight: .bold))
                Text("We sent a 6-digit code to your registered device. Enter it below to continue.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            Text("Demo code: \(viewModel.hintCode)")
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("transfer.otp.hint")

            TextField("123456", text: $viewModel.entered)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .font(.system(.largeTitle, design: .monospaced, weight: .bold))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 240)
                .padding()
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(FinColors.surfaceElevated)
                )
                .accessibilityIdentifier("transfer.otp.field")

            if let error = viewModel.error {
                Text(error.errorDescription ?? "")
                    .font(.footnote)
                    .foregroundStyle(FinColors.loss)
                    .accessibilityIdentifier("transfer.otp.error")
            }

            Button("Resend code", action: viewModel.resend)
                .font(.footnote)

            Spacer()

            Button(action: viewModel.verify) {
                Text("Verify")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(viewModel.entered.count != 6)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .accessibilityIdentifier("transfer.otp.verify")
        }
        .padding(.top, 32)
        .navigationTitle("Verify")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("transfer.otp.view")
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        TransferOTPView(viewModel: TransferOTPViewModel(otp: PreviewOTPUseCase()))
    }
}
#endif
