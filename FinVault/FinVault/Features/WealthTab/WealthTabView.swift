import SwiftUI

struct WealthTabView: View {
    var body: some View {
        NavigationStack {
            EmptyStateView(title: "Wealth coming soon", message: "Portfolio, holdings, and goals live here.")
                .navigationTitle("Wealth")
                .navigationBarTitleDisplayMode(.inline)
        }
        .accessibilityIdentifier("wealth.view")
    }
}

#if DEBUG
#Preview {
    WealthTabView()
}
#endif

