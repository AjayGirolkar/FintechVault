import SwiftUI

struct RootTabView: View {
    @Bindable var coordinator: RootTabCoordinator

    var body: some View {
        TabView(selection: $coordinator.selectedTab) {
            NavigationStack(path: $coordinator.homeCoordinator.path) {
                coordinator.homeCoordinator.rootView()
            }
            .tabItem { Label("Home", systemImage: "house") }
            .tag(TabID.home)

            NavigationStack(path: $coordinator.wealthCoordinator.path) {
                coordinator.wealthCoordinator.rootView()
            }
            .tabItem { Label("Wealth", systemImage: "chart.pie") }
            .tag(TabID.wealth)

            TransactionsTabView(coordinator: coordinator.transactionsCoordinator)
                .tabItem { Label("Transactions", systemImage: "arrow.left.arrow.right") }
                .tag(TabID.transactions)

            NavigationStack(path: $coordinator.accountsCoordinator.path) {
                coordinator.accountsCoordinator.rootView()
            }
            .tabItem { Label("Accounts", systemImage: "creditcard") }
            .tag(TabID.accounts)

            ProfileTabView(coordinator: coordinator.profileCoordinator)
                .tabItem { Label("Profile", systemImage: "person.crop.circle") }
                .tag(TabID.profile)
        }
        .accessibilityIdentifier("rootTab.view")
    }
}

#if DEBUG
#Preview {
    RootTabView(coordinator: RootTabCoordinator(container: AppContainer(launchArguments: []), preferences: UserPreferences(), onLogout: {}))
        .environment(UserPreferences())
}
#endif

