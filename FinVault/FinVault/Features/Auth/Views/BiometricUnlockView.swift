import SwiftUI

struct BiometricUnlockView: View {
    @Bindable var viewModel: BiometricUnlockViewModel

    var body: some View {
        VStack(spacing: FinSpacing.lg) {
            Image(systemName: "faceid")
                .font(.system(size: 48))
                .foregroundStyle(FinColors.accent)

            Text("Unlock with Face ID")
                .font(FinTypography.sectionTitle())

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(FinTypography.caption())
                    .foregroundStyle(FinColors.danger)
            }

            FinPrimaryButton(title: "Unlock") {
                Task { await viewModel.unlock() }
            }
            .disabled(!viewModel.isAvailable)
        }
        .padding(FinSpacing.lg)
    }
}
