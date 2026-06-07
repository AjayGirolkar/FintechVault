import SwiftUI

struct UnlockView: View {
    @Bindable var viewModel: UnlockViewModel

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: viewModel.symbol)
                .font(.system(size: 80, weight: .semibold))
                .foregroundStyle(.tint)
            Text("Unlock FinVault")
                .font(.system(.title, design: .rounded, weight: .bold))
            Text(viewModel.message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            if let error = viewModel.error {
                Text(error.errorDescription ?? "")
                    .font(.footnote)
                    .foregroundStyle(FinColors.loss)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .accessibilityIdentifier("unlock.error")
            }
            Spacer()

            Button(action: { Task { await viewModel.unlock() } }) {
                HStack {
                    if viewModel.isAuthenticating {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: viewModel.symbol)
                    }
                    Text(viewModel.buttonLabel)
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(viewModel.isAuthenticating)
            .padding(.horizontal, 24)
            .accessibilityIdentifier("unlock.cta")

            #if DEBUG
            Button("Mock Login (Debug)") { viewModel.mockUnlock() }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.bottom, 44)
                .accessibilityIdentifier("unlock.mockLogin")
            #else
            Spacer().frame(height: 44)
            #endif
        }
        .background(FinColors.surface.ignoresSafeArea())
        .accessibilityIdentifier("unlock.view")
        .task { await viewModel.onAppear() }
    }
}

#if DEBUG
#Preview("Face ID available") {
    UnlockView(viewModel: UnlockViewModel(
        useCase: PreviewUnlockUseCase(),
        onUnlocked: {}
    ))
}

#Preview("Locked out") {
    UnlockView(viewModel: UnlockViewModel(
        useCase: PreviewUnlockUseCase(availabilityValue: .lockedOut),
        onUnlocked: {}
    ))
}

#Preview("Not enrolled") {
    UnlockView(viewModel: UnlockViewModel(
        useCase: PreviewUnlockUseCase(availabilityValue: .notEnrolled),
        onUnlocked: {}
    ))
}
#endif
