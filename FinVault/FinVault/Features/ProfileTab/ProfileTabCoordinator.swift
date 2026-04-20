import Observation
import SwiftUI

@Observable
@MainActor
final class ProfileTabCoordinator {
    let settingsViewModel: SettingsViewModel

    init(container: AppContainer, onLogout: @escaping () -> Void) {
        self.settingsViewModel = SettingsViewModel(
            unlock: container.makeUnlockUseCase(),
            rotateKey: container.makeRotateKeyUseCase(),
            auditLog: container.auditLogRepository,
            appAttest: container.appAttestService,
            onLogout: onLogout
        )
    }
}

