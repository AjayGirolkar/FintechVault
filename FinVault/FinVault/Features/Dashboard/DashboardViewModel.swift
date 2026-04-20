import Observation
import Foundation

@Observable
@MainActor
final class DashboardViewModel {
    enum State: Equatable {
        case loading
        case loaded(DashboardSnapshot)
        case error(VaultError)
    }

    private(set) var state: State = .loading

    private let useCase: any LoadDashboardUseCasing
    private let onSelectAccount: (UUID) -> Void
    private let onOpenTransfer: () -> Void
    private let onOpenSettings: () -> Void

    init(
        useCase: any LoadDashboardUseCasing,
        onSelectAccount: @escaping (UUID) -> Void,
        onOpenTransfer: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void
    ) {
        self.useCase = useCase
        self.onSelectAccount = onSelectAccount
        self.onOpenTransfer = onOpenTransfer
        self.onOpenSettings = onOpenSettings
    }

    func onAppear() async {
        if case .loaded = state { return }
        await reload()
    }

    func reload() async {
        state = .loading
        do {
            let snapshot = try await useCase.execute()
            state = .loaded(snapshot)
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.validation(.unknown))
        }
    }

    func selectAccount(_ id: UUID) { onSelectAccount(id) }
    func openTransfer() { onOpenTransfer() }
    func openSettings() { onOpenSettings() }
}
