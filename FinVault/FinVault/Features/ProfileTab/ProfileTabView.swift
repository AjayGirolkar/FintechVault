import SwiftUI

struct ProfileTabView: View {
    @Bindable var coordinator: ProfileTabCoordinator

    var body: some View {
        NavigationStack {
            SettingsView(viewModel: coordinator.settingsViewModel)
        }
        .accessibilityIdentifier("profile.view")
    }
}

#if DEBUG
#Preview {
    ProfileTabView(coordinator: ProfileTabCoordinator(container: AppContainer(launchArguments: []), onLogout: {}))
        .environment(UserPreferences())
}
#endif

