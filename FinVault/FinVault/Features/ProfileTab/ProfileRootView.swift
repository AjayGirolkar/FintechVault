import SwiftUI

struct ProfileRootView: View {
    @State private var viewModel: ProfileViewModel
    private let coordinator: ProfileTabCoordinator

    init(coordinator: ProfileTabCoordinator) {
        self.coordinator = coordinator
        let container = coordinator.appContainer
        _viewModel = State(initialValue: ProfileViewModel(
            useCase: container.makeLoadProfileUseCase(),
            onNavigate: { [weak coordinator] route in coordinator?.push(route) },
            onLogout: coordinator.onLogout
        ))
    }

    var body: some View {
        content
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.large)
            .task { await viewModel.onAppear() }
            .confirmationDialog(
                "Log out of FinVault?",
                isPresented: Binding(
                    get: { viewModel.showLogoutConfirmation },
                    set: { if !$0 { viewModel.cancelLogout() } }
                ),
                titleVisibility: .visible
            ) {
                Button("Log Out", role: .destructive) { viewModel.logout() }
                Button("Cancel", role: .cancel) { viewModel.cancelLogout() }
            }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView()
        case .error(let error):
            // Keep a logout escape hatch on the failure path — otherwise a profile-load error (e.g. a
            // dropped session) traps the user on a screen with no way back to the sign-in flow.
            VStack(spacing: 24) {
                ErrorView(error: error, retry: { Task { await viewModel.onAppear() } })
                Button(role: .destructive) {
                    viewModel.confirmLogout()
                } label: {
                    Label("Log Out", systemImage: "rectangle.portrait.and.arrow.right")
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("profile.error.logout")
            }
        case .loaded(let snapshot):
            loadedList(snapshot)
        }
    }

    @ViewBuilder
    private func loadedList(_ snapshot: ProfileSnapshot) -> some View {
        List {
            Section {
                ProfileHeaderCard(profile: snapshot.profile)
                    .listRowInsets(.init(top: 0, leading: 0, bottom: 0, trailing: 0))
                    .listRowBackground(Color.clear)
            }

            Section("My Profile") {
                navRow("Personal Details",
                       icon: "person.text.rectangle",
                       subtitle: snapshot.profile.email) { viewModel.navigate(to: .personalDetails) }
                navRow("Saved Addresses",
                       icon: "location",
                       subtitle: pluralise(snapshot.addresses.count, "address", "addresses")) { viewModel.navigate(to: .addressesList) }
                navRow("Beneficiaries",
                       icon: "person.2",
                       subtitle: "\(snapshot.beneficiaries.count) linked") { viewModel.navigate(to: .beneficiariesList) }
            }

            Section("Payments") {
                navRow("Payment Preferences",
                       icon: "indianrupeesign.circle",
                       subtitle: snapshot.paymentPreferences.defaultUPIID) { viewModel.navigate(to: .settingsPayments) }
            }

            Section("Settings") {
                navRow("App Settings",   icon: "gearshape",   subtitle: nil) { viewModel.navigate(to: .settingsApp) }
                navRow("Security",       icon: "lock.shield", subtitle: nil) { viewModel.navigate(to: .settingsSecurity) }
                navRow("Privacy & Data", icon: "hand.raised", subtitle: nil) { viewModel.navigate(to: .settingsPrivacy) }
            }

            Section("Support") {
                navRow("Help & Support", icon: "questionmark.circle",      subtitle: nil) { viewModel.navigate(to: .supportHub) }
                navRow("Audit Log",      icon: "doc.text.magnifyingglass", subtitle: nil) { viewModel.navigate(to: .auditLog) }
            }

            Section("Legal") {
                navRow("Terms & Conditions",    icon: "doc.plaintext",    subtitle: nil) { viewModel.navigate(to: .legalTerms) }
                navRow("Privacy Policy",        icon: "hand.raised.fill", subtitle: nil) { viewModel.navigate(to: .legalPrivacyPolicy) }
                navRow("Open Source Licences",  icon: "books.vertical",   subtitle: nil) { viewModel.navigate(to: .legalLicences) }
            }

            Section {
                Button(role: .destructive) {
                    viewModel.confirmLogout()
                } label: {
                    HStack {
                        Spacer()
                        Label("Log Out", systemImage: "rectangle.portrait.and.arrow.right")
                        Spacer()
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .accessibilityIdentifier("profile.root")
    }

    @ViewBuilder
    private func navRow(
        _ title: String,
        icon: String,
        subtitle: String?,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .frame(width: 24)
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundStyle(.primary)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .buttonStyle(.plain)
    }

    private func pluralise(_ n: Int, _ singular: String, _ plural: String) -> String {
        "\(n) \(n == 1 ? singular : plural)"
    }
}
