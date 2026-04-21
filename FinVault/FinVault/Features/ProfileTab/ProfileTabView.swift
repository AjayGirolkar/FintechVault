import SwiftUI

struct ProfileTabView: View {
    @Bindable var coordinator: ProfileTabCoordinator

    var body: some View {
        NavigationStack(path: $coordinator.path) {
            ProfileRootView(coordinator: coordinator)
                .navigationDestination(for: ProfileRoute.self) { route in
                    destinationView(for: route)
                }
        }
        .sheet(item: $coordinator.sheet) { sheet in
            sheetView(for: sheet)
        }
        .accessibilityIdentifier("profile.view")
    }

    @ViewBuilder
    private func destinationView(for route: ProfileRoute) -> some View {
        switch route {
        case .personalDetails:
            ProfileSubScreenStub(title: "Personal Details")
        case .addressesList:
            ProfileSubScreenStub(title: "Saved Addresses")
        case .addressEditor(let id):
            ProfileSubScreenStub(title: id == nil ? "Add Address" : "Edit Address")
        case .beneficiariesList:
            ProfileSubScreenStub(title: "Beneficiaries")
        case .beneficiaryEditor(let id):
            ProfileSubScreenStub(title: id == nil ? "Add Beneficiary" : "Edit Beneficiary")
        case .settingsHub:
            ProfileSubScreenStub(title: "Settings")
        case .settingsApp:
            ProfileSubScreenStub(title: "App Settings")
        case .settingsSecurity:
            SettingsView(viewModel: coordinator.settingsViewModel)
        case .settingsPayments:
            ProfileSubScreenStub(title: "Payment Preferences")
        case .settingsPrivacy:
            ProfileSubScreenStub(title: "Privacy & Data")
        case .auditLog:
            ProfileSubScreenStub(title: "Audit Log")
        case .supportHub:
            ProfileSubScreenStub(title: "Help & Support")
        case .supportTicket:
            ProfileSubScreenStub(title: "Support Ticket")
        case .legalHub:
            ProfileSubScreenStub(title: "Legal")
        case .legalTerms:
            ProfileSubScreenStub(title: "Terms & Conditions")
        case .legalPrivacyPolicy:
            ProfileSubScreenStub(title: "Privacy Policy")
        case .legalLicences:
            ProfileSubScreenStub(title: "Open Source Licences")
        }
    }

    @ViewBuilder
    private func sheetView(for sheet: ProfileSheet) -> some View {
        switch sheet {
        case .confirmLogout:
            EmptyView()
        case .confirmDeleteAccount:
            ProfileSubScreenStub(title: "Delete Account")
                .presentationDetents([.medium])
        case .revealPAN:
            ProfileSubScreenStub(title: "Reveal PAN")
                .presentationDetents([.medium])
        case .revealAadhaar:
            ProfileSubScreenStub(title: "Reveal Aadhaar")
                .presentationDetents([.medium])
        }
    }
}

#if DEBUG
#Preview {
    ProfileTabView(coordinator: ProfileTabCoordinator(
        container: AppContainer(launchArguments: []),
        onLogout: {}
    ))
    .environment(UserPreferences())
}
#endif
