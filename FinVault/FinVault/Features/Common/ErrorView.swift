import SwiftUI

struct ErrorView: View {
    let error: VaultError
    let retry: (() -> Void)?

    var body: some View {
        ContentUnavailableView {
            Label("Something went wrong", systemImage: "exclamationmark.triangle")
        } description: {
            Text(error.errorDescription ?? "Unexpected error")
        } actions: {
            if let retry {
                Button("Try again", action: retry)
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("error.retry")
            }
        }
        .accessibilityIdentifier("error.view")
    }
}

#if DEBUG
#Preview("Biometric") {
    ErrorView(error: .biometric(.authenticationFailed), retry: {})
}

#Preview("Network offline, no retry") {
    ErrorView(error: .network(.offline), retry: nil)
}

#Preview("Validation") {
    ErrorView(error: .validation(.amountExceedsBalance), retry: {})
}
#endif
