import SwiftUI

struct RevealSensitiveFieldSheetView: View {
    @Bindable var viewModel: RevealSensitiveFieldSheetViewModel

    private var fieldTitle: String {
        switch viewModel.field {
        case .pan:    "PAN"
        case .aadhaar: "Aadhaar"
        }
    }

    private var isAuthenticating: Bool {
        if case .authenticating = viewModel.state { return true }
        return false
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(fieldTitle)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { viewModel.dismiss() }
                            .disabled(isAuthenticating)
                    }
                }
        }
        .task { await viewModel.onAppear() }
        .interactiveDismissDisabled(isAuthenticating)
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .authenticating:
            authenticatingView
        case .revealed(let value):
            revealedView(value)
        case .failed(let error):
            failedView(error)
        }
    }

    private var authenticatingView: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "faceid")
                .font(.system(size: 60))
                .foregroundColor(FinColors.accent)
                .symbolEffect(.pulse)
            VStack(spacing: 8) {
                Text("Face ID Required")
                    .font(.title3.bold())
                Text("Authenticate to reveal your \(fieldTitle)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            ProgressView()
                .controlSize(.large)
                .padding(.top, 4)
            Spacer()
        }
        .padding(.horizontal, 32)
    }

    private func revealedView(_ value: String) -> some View {
        VStack(spacing: 32) {
            Spacer()
            VStack(spacing: 20) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(FinColors.gain)

                Text(value)
                    .font(.system(size: 26, weight: .semibold, design: .monospaced))
                    .tracking(3)
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
                    .accessibilityLabel("\(fieldTitle) revealed: \(value)")

                HStack(spacing: 10) {
                    countdownRing
                    Text("Auto-hides in \(viewModel.secondsRemaining)s")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            .padding(28)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
            .shadow(color: .black.opacity(0.06), radius: 12, y: 4)

            Button {
                viewModel.dismiss()
            } label: {
                Label("Done", systemImage: "checkmark")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            Spacer()
        }
        .padding(.horizontal, 24)
    }

    private func failedView(_ error: VaultError) -> some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 52))
                .foregroundStyle(FinColors.warning)
            VStack(spacing: 8) {
                Text("Authentication Failed")
                    .font(.title3.bold())
                Text(error.errorDescription ?? "An error occurred.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            HStack(spacing: 12) {
                Button("Cancel") { viewModel.dismiss() }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                Button("Try Again") { Task { await viewModel.retry() } }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
            Spacer()
        }
        .padding(.horizontal, 32)
    }

    private var countdownRing: some View {
        ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.2), lineWidth: 3)
            Circle()
                .trim(from: 0, to: CGFloat(viewModel.secondsRemaining) / 15.0)
                .stroke(
                    FinColors.accent,
                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: viewModel.secondsRemaining)
            Text("\(viewModel.secondsRemaining)")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .frame(width: 40, height: 40)
    }
}

#if DEBUG
#Preview("Revealed") {
    let vm = RevealSensitiveFieldSheetViewModel(
        field: .pan,
        loadUseCase: AppContainer(launchArguments: []).makeLoadProfileUseCase(),
        revealUseCase: AppContainer(launchArguments: []).makeRevealSensitiveFieldUseCase(),
        onDismiss: {}
    )
    return RevealSensitiveFieldSheetView(viewModel: vm)
        .presentationDetents([.medium])
}
#endif
