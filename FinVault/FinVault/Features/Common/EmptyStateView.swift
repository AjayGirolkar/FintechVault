import SwiftUI

struct EmptyStateView: View {
    var title: String = "Nothing here yet"
    var message: String?
    var systemImage: String = "tray"

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            if let message { Text(message) }
        }
        .accessibilityIdentifier("empty.view")
    }
}

#if DEBUG
#Preview("Default") {
    EmptyStateView()
}

#Preview("Custom") {
    EmptyStateView(
        title: "No recent activity",
        message: "Your transactions from the last 30 days will appear here.",
        systemImage: "tray"
    )
}
#endif
