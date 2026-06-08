import Foundation
import Testing
@testable import FinVault

/// Counts how many times the snapshot is loaded — used to prove `onAppear` short-circuits
/// once a snapshot is already loaded.
private final class CountingHomeUseCase: LoadHomeSnapshotUseCasing, @unchecked Sendable {
    private(set) var callCount = 0
    let snapshot: HomeSnapshot
    init(snapshot: HomeSnapshot = PreviewFactory.homeSnapshot) { self.snapshot = snapshot }
    func execute(now: Date) async throws -> HomeSnapshot {
        callCount += 1
        return snapshot
    }
}

@Suite("HomeTabViewModel")
@MainActor
struct HomeTabViewModelTests {

    private func makePreferences(displayName: String = "Ajay Girolkar") -> UserPreferences {
        let defaults = UserDefaults(suiteName: "test.\(UUID().uuidString)")!
        let prefs = UserPreferences(userDefaults: defaults)
        prefs.displayName = displayName
        return prefs
    }

    private func makeVM(
        snapshot: HomeSnapshot = PreviewFactory.homeSnapshot,
        error: VaultError? = nil,
        preferences: UserPreferences? = nil
    ) -> HomeTabViewModel {
        let useCase = PreviewLoadHomeSnapshotUseCase(snapshot: snapshot, error: error)
        return HomeTabViewModel(useCase: useCase, preferences: preferences ?? makePreferences())
    }

    @Test func reload_success_setsLoaded() async {
        let vm = makeVM()
        await vm.reload()
        guard case .loaded = vm.state else {
            Issue.record("expected .loaded, got \(vm.state)"); return
        }
    }

    @Test func reload_failure_setsError() async {
        let vm = makeVM(error: .wealth(.portfolioLoadFailed))
        await vm.reload()
        #expect(vm.state == .error(.wealth(.portfolioLoadFailed)))
    }

    @Test func loaded_personalizesGreeting_andInitials_fromDisplayName() async {
        let vm = makeVM(preferences: makePreferences(displayName: "Ajay Girolkar"))
        await vm.reload()
        guard case .loaded(let snap) = vm.state else { Issue.record("not loaded"); return }
        #expect(snap.greeting.contains("Ajay Girolkar"))
        #expect(snap.avatarInitials == "AG")
    }

    @Test func onAppear_loadsOnce_thenSkipsWhenAlreadyLoaded() async {
        let useCase = CountingHomeUseCase()
        let vm = HomeTabViewModel(useCase: useCase, preferences: makePreferences())
        await vm.onAppear()
        await vm.onAppear()
        #expect(useCase.callCount == 1)
    }

    @Test func dismissOffer_removesOfferFromLoadedSnapshot() async {
        let vm = makeVM()
        await vm.reload()
        guard case .loaded(let before) = vm.state, let first = before.offers.first else {
            Issue.record("expected at least one offer to dismiss"); return
        }
        vm.dismissOffer(id: first.id)
        guard case .loaded(let after) = vm.state else { Issue.record("not loaded after dismiss"); return }
        #expect(!after.offers.contains { $0.id == first.id })
    }

    @Test func tapHero_invokesRoutingClosure() {
        var tapped = false
        let vm = HomeTabViewModel(
            useCase: PreviewLoadHomeSnapshotUseCase(),
            preferences: makePreferences(),
            onTapHero: { tapped = true }
        )
        vm.tapHero()
        #expect(tapped)
    }
}
