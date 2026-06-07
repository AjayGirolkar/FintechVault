import SwiftUI

struct SettingsHubView: View {
    @Bindable var viewModel: SettingsHubViewModel

    var body: some View {
        List {
            Section {
                settingsRow(
                    icon: "iphone",
                    iconColor: .blue,
                    title: "App Settings",
                    subtitle: "Theme, Face ID, notifications"
                ) { viewModel.openAppSettings() }

                settingsRow(
                    icon: "lock.shield.fill",
                    iconColor: FinColors.gain,
                    title: "Security",
                    subtitle: "Key rotation, audit log, attestation"
                ) { viewModel.openSecurity() }

                settingsRow(
                    icon: "indianrupeesign.circle.fill",
                    iconColor: FinColors.warning,
                    title: "Payment Preferences",
                    subtitle: "UPI ID, transaction limits"
                ) { viewModel.openPayments() }

                settingsRow(
                    icon: "hand.raised.fill",
                    iconColor: .purple,
                    title: "Privacy & Data",
                    subtitle: "Export data, delete account"
                ) { viewModel.openPrivacy() }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("settings.hub")
    }

    @ViewBuilder
    private func settingsRow(
        icon: String,
        iconColor: Color,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(iconColor)
                        .frame(width: 34, height: 34)
                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .fontWeight(.medium)
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        SettingsHubView(viewModel: SettingsHubViewModel(onNavigate: { _ in }))
    }
    .environment(UserPreferences())
}
#endif
