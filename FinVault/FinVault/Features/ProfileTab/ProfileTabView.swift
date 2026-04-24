import SwiftUI

struct ProfileTabView: View {
    @Bindable var coordinator: ProfileTabCoordinator
    @Environment(UserPreferences.self) private var preferences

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
            PersonalDetailsView(viewModel: PersonalDetailsViewModel(
                loadUseCase: coordinator.appContainer.makeLoadProfileUseCase(),
                updateUseCase: coordinator.appContainer.makeUpdateProfileUseCase(),
                revealUseCase: coordinator.appContainer.makeRevealSensitiveFieldUseCase(),
                onReveal: { [weak coordinator] field in
                    coordinator?.sheet = field == .pan ? .revealPAN : .revealAadhaar
                }
            ))
        case .addressesList:
            AddressesListView(viewModel: AddressesListViewModel(
                loadUseCase: coordinator.appContainer.makeLoadProfileUseCase(),
                addressUseCase: coordinator.appContainer.makeUpsertAddressUseCase(),
                onNavigate: { [weak coordinator] route in coordinator?.push(route) }
            ))
        case .addressEditor(let id):
            AddressEditorView(viewModel: AddressEditorViewModel(
                addressID: id,
                loadUseCase: coordinator.appContainer.makeLoadProfileUseCase(),
                upsertUseCase: coordinator.appContainer.makeUpsertAddressUseCase()
            ))
        case .beneficiariesList:
            BeneficiariesListView(viewModel: BeneficiariesListViewModel(
                useCase: coordinator.appContainer.makeManageBeneficiariesUseCase(),
                onNavigate: { [weak coordinator] route in coordinator?.push(route) }
            ))
        case .beneficiaryEditor(let id):
            BeneficiaryEditorView(viewModel: BeneficiaryEditorViewModel(
                beneficiaryID: id,
                useCase: coordinator.appContainer.makeManageBeneficiariesUseCase()
            ))
        case .settingsHub:
            SettingsHubView(viewModel: SettingsHubViewModel(
                onNavigate: { [weak coordinator] route in coordinator?.push(route) }
            ))
        case .settingsApp:
            AppSettingsView(viewModel: AppSettingsViewModel(preferences: preferences))
        case .settingsSecurity:
            SettingsView(viewModel: coordinator.settingsViewModel)
        case .settingsPayments:
            PaymentPreferencesView(viewModel: PaymentPreferencesViewModel(
                loadUseCase: coordinator.appContainer.makeLoadProfileUseCase(),
                updateUseCase: coordinator.appContainer.makeUpdatePaymentPreferencesUseCase()
            ))
        case .settingsPrivacy:
            PrivacyDataView(viewModel: PrivacyDataViewModel(
                exportUseCase: coordinator.appContainer.makeExportDataUseCase(),
                deleteUseCase: coordinator.appContainer.makeDeleteAccountUseCase(),
                onAccountDeleted: coordinator.onLogout
            ))
        case .auditLog:
            AuditLogView(viewModel: AuditLogViewModel(
                auditLog: coordinator.appContainer.auditLogRepository
            ))
        case .supportHub:
            SupportHubView(viewModel: SupportHubViewModel(
                onNavigate: { [weak coordinator] route in coordinator?.push(route) }
            ))
        case .supportTicket:
            SupportTicketView()
        case .legalHub:
            LegalHubView(
                onNavigate: { [weak coordinator] route in coordinator?.push(route) }
            )
        case .legalTerms:
            LegalTermsView()
        case .legalPrivacyPolicy:
            LegalPrivacyPolicyView()
        case .legalLicences:
            LegalLicencesView()
        }
    }

    @ViewBuilder
    private func sheetView(for sheet: ProfileSheet) -> some View {
        switch sheet {
        case .confirmLogout:
            ConfirmLogoutView(
                onLogout: {
                    coordinator.dismissSheet()
                    coordinator.onLogout()
                },
                onDismiss: { coordinator.dismissSheet() }
            )
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)

        case .confirmDeleteAccount:
            ConfirmDeleteAccountView(
                viewModel: ConfirmDeleteAccountViewModel(
                    deleteUseCase: coordinator.appContainer.makeDeleteAccountUseCase(),
                    onDeleted: {
                        coordinator.dismissSheet()
                        coordinator.onLogout()
                    },
                    onDismiss: { coordinator.dismissSheet() }
                )
            )
            .presentationDetents([.large])

        case .revealPAN:
            RevealSensitiveFieldSheetView(viewModel: RevealSensitiveFieldSheetViewModel(
                field: .pan,
                loadUseCase: coordinator.appContainer.makeLoadProfileUseCase(),
                revealUseCase: coordinator.appContainer.makeRevealSensitiveFieldUseCase(),
                onDismiss: { coordinator.dismissSheet() }
            ))
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)

        case .revealAadhaar:
            RevealSensitiveFieldSheetView(viewModel: RevealSensitiveFieldSheetViewModel(
                field: .aadhaar,
                loadUseCase: coordinator.appContainer.makeLoadProfileUseCase(),
                revealUseCase: coordinator.appContainer.makeRevealSensitiveFieldUseCase(),
                onDismiss: { coordinator.dismissSheet() }
            ))
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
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
