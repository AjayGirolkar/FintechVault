import Observation

@Observable
@MainActor
final class AppSettingsViewModel {
    let preferences: UserPreferences

    init(preferences: UserPreferences) {
        self.preferences = preferences
    }
}
