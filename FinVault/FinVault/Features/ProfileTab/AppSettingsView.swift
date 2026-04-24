import SwiftUI

struct AppSettingsView: View {
    @Bindable var viewModel: AppSettingsViewModel

    var body: some View {
        List {
            appearanceSection
            securitySection
            notificationsSection
        }
        .listStyle(.insetGrouped)
        .navigationTitle("App Settings")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("settings.app")
    }

    private var appearanceSection: some View {
        Section("Appearance") {
            Picker("Theme", selection: Binding(
                get: { viewModel.preferences.theme },
                set: { viewModel.preferences.theme = $0 }
            )) {
                ForEach(AppTheme.allCases, id: \.self) { theme in
                    Text(theme.displayTitle).tag(theme)
                }
            }
            .pickerStyle(.segmented)
            .listRowSeparator(.hidden)
        }
    }

    private var securitySection: some View {
        Section("Security") {
            Toggle(isOn: Binding(
                get: { viewModel.preferences.faceIDEnabled },
                set: { viewModel.preferences.faceIDEnabled = $0 }
            )) {
                Label("Require Face ID / Touch ID", systemImage: "faceid")
            }

            Picker("Auto-lock", selection: Binding(
                get: { viewModel.preferences.lockTimer },
                set: { viewModel.preferences.lockTimer = $0 }
            )) {
                ForEach(LockTimer.allCases, id: \.self) { timer in
                    Text(timer.displayTitle).tag(timer)
                }
            }

            Toggle(isOn: Binding(
                get: { viewModel.preferences.screenshotWarning },
                set: { viewModel.preferences.screenshotWarning = $0 }
            )) {
                Label("Screenshot warning", systemImage: "camera.viewfinder")
            }

            Toggle(isOn: Binding(
                get: { viewModel.preferences.hideAmounts },
                set: { viewModel.preferences.hideAmounts = $0 }
            )) {
                Label("Hide amounts", systemImage: "eye.slash")
            }
        }
    }

    private var notificationsSection: some View {
        Section("Notifications") {
            Toggle(isOn: Binding(
                get: { viewModel.preferences.notifTransactionAlerts },
                set: { viewModel.preferences.notifTransactionAlerts = $0 }
            )) {
                Label("Transaction alerts", systemImage: "arrow.left.arrow.right.circle")
            }

            Toggle(isOn: Binding(
                get: { viewModel.preferences.notifSecurityAlerts },
                set: { viewModel.preferences.notifSecurityAlerts = $0 }
            )) {
                Label("Security alerts", systemImage: "lock.shield")
            }

            Toggle(isOn: Binding(
                get: { viewModel.preferences.notifBillReminders },
                set: { viewModel.preferences.notifBillReminders = $0 }
            )) {
                Label("Bill reminders", systemImage: "doc.text")
            }

            Toggle(isOn: Binding(
                get: { viewModel.preferences.notifPromotionalOffers },
                set: { viewModel.preferences.notifPromotionalOffers = $0 }
            )) {
                Label("Promotional offers", systemImage: "tag")
            }
        }
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        AppSettingsView(viewModel: AppSettingsViewModel(preferences: UserPreferences()))
    }
    .environment(UserPreferences())
}
#endif
