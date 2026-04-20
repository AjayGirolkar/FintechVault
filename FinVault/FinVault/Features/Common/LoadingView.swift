import SwiftUI

struct LoadingView: View {
    var message: String?

    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
            if let message {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("loading.view")
    }
}

#if DEBUG
#Preview("Default") {
    LoadingView()
}

#Preview("With message") {
    LoadingView(message: "Loading your accounts…")
}
#endif
