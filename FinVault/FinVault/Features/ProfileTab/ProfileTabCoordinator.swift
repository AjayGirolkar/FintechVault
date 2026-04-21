import Observation
import SwiftUI

@Observable
@MainActor
final class ProfileTabCoordinator {
    var path: [ProfileRoute] = []
    var sheet: ProfileSheet?

    let onLogout: () -> Void
    let settingsViewModel: SettingsViewModel
    private let container: AppContainer

    init(container: AppContainer, onLogout: @escaping () -> Void) {
        self.container = container
        self.onLogout = onLogout
        self.settingsViewModel = SettingsViewModel(
            unlock: container.makeUnlockUseCase(),
            rotateKey: container.makeRotateKeyUseCase(),
            auditLog: container.auditLogRepository,
            appAttest: container.appAttestService,
            onLogout: onLogout
        )
    }

    func push(_ route: ProfileRoute) { path.append(route) }
    func popToRoot() { path.removeAll() }
    func dismissSheet() { sheet = nil }

    var appContainer: AppContainer { container }
}
