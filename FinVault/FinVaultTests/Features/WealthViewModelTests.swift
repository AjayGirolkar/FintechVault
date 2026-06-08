import Foundation
import Testing
@testable import FinVault

private struct StubPortfolioUseCase: LoadPortfolioUseCasing {
    var snapshot: PortfolioSnapshot
    var error: VaultError?
    func execute() async throws -> PortfolioSnapshot {
        if let error { throw error }
        return snapshot
    }
}

@Suite("WealthViewModel")
@MainActor
struct WealthViewModelTests {

    private func makePreferences() -> UserPreferences {
        UserPreferences(userDefaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!)
    }

    private func emptySnapshot() -> PortfolioSnapshot {
        PortfolioSnapshot(
            netWorth: .zero, netWorthDelta: .zero, netWorthDeltaPercent: 0,
            allTimeDelta: .zero, allTimeDeltaPercent: 0,
            netWorthHistory: [], assetClasses: [], sips: [], goals: []
        )
    }

    private func loadedSnapshot() -> PortfolioSnapshot {
        let summary = AssetClassSummary(
            id: UUID(), assetClass: .stocks,
            currentValue: Money(amount: 1_000), investedValue: Money(amount: 900),
            dayDelta: Money(amount: 10), dayDeltaPercent: 1.0, allTimeDeltaPercent: 11.1,
            sparkline: [1, 2, 3], allocationPercent: 100
        )
        return PortfolioSnapshot(
            netWorth: Money(amount: 1_000), netWorthDelta: Money(amount: 10), netWorthDeltaPercent: 1.0,
            allTimeDelta: Money(amount: 100), allTimeDeltaPercent: 11.1,
            netWorthHistory: [], assetClasses: [summary], sips: [], goals: []
        )
    }

    private func makeVM(snapshot: PortfolioSnapshot, error: VaultError? = nil) -> WealthViewModel {
        WealthViewModel(
            loadPortfolio: StubPortfolioUseCase(snapshot: snapshot, error: error),
            preferences: makePreferences()
        )
    }

    @Test func reload_emptySnapshot_setsEmpty() async {
        let vm = makeVM(snapshot: emptySnapshot())
        await vm.reload()
        guard case .empty = vm.state else { Issue.record("expected .empty, got \(vm.state)"); return }
    }

    @Test func reload_nonEmptySnapshot_setsLoaded() async {
        let vm = makeVM(snapshot: loadedSnapshot())
        await vm.reload()
        guard case .loaded(let snap) = vm.state else { Issue.record("expected .loaded"); return }
        #expect(snap.assetClasses.count == 1)
    }

    @Test func reload_failure_setsError() async {
        let vm = makeVM(snapshot: emptySnapshot(), error: .wealth(.portfolioLoadFailed))
        await vm.reload()
        guard case .error(let err) = vm.state else { Issue.record("expected .error"); return }
        #expect(err == .wealth(.portfolioLoadFailed))
    }

    @Test func tapAssetClass_navigatesToClassHoldings() {
        let vm = makeVM(snapshot: loadedSnapshot())
        var captured: WealthRoute?
        vm.onNavigate = { captured = $0 }
        vm.tapAssetClass(.stocks)
        guard case .classHoldings(let ac) = captured else { Issue.record("no classHoldings route"); return }
        #expect(ac == .stocks)
    }

    @Test func tapSIPsSeeAll_navigatesToSIPsList() {
        let vm = makeVM(snapshot: loadedSnapshot())
        var captured: WealthRoute?
        vm.onNavigate = { captured = $0 }
        vm.tapSIPsSeeAll()
        guard case .sipsList = captured else { Issue.record("expected .sipsList"); return }
    }
}
