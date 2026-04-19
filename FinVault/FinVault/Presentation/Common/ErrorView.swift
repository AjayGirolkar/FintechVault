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
