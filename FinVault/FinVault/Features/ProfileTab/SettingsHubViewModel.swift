import Observation

@Observable
@MainActor
final class SettingsHubViewModel {
    private let onNavigate: (ProfileRoute) -> Void

    init(onNavigate: @escaping (ProfileRoute) -> Void) {
        self.onNavigate = onNavigate
    }

    func openAppSettings()    { onNavigate(.settingsApp) }
    func openSecurity()       { onNavigate(.settingsSecurity) }
    func openPayments()       { onNavigate(.settingsPayments) }
    func openPrivacy()        { onNavigate(.settingsPrivacy) }
}
