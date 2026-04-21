import Observation
import Foundation
import OSLog

@Observable
@MainActor
final class WealthViewModel {
    enum State {
        case loading
        case empty
        case loaded(PortfolioSnapshot)
        case error(VaultError)
    }

    private(set) var state: State = .loading

    private let loadPortfolio: any LoadPortfolioUseCasing
    let preferences: UserPreferences

    var onNavigate: ((WealthRoute) -> Void)?
    var onPresentSheet: ((WealthSheet) -> Void)?

    init(loadPortfolio: any LoadPortfolioUseCasing, preferences: UserPreferences) {
        self.loadPortfolio = loadPortfolio
        self.preferences = preferences
    }

    func onAppear() async {
        if case .loaded = state { return }
        await reload()
    }

    func reload() async {
        state = .loading
        do {
            let snapshot = try await loadPortfolio.execute()
            state = snapshot.isEmpty ? .empty : .loaded(snapshot)
        } catch let error as VaultError {
            Logger.ui.error("Wealth portfolio load failed: \(error.failureReason ?? "unknown", privacy: .private)")
            state = .error(error)
        } catch {
            state = .error(.wealth(.portfolioLoadFailed))
        }
    }

    func tapAssetClass(_ assetClass: AssetClass) {
        onNavigate?(.classHoldings(assetClass))
    }

    func tapDonutSegment(_ assetClass: AssetClass) {
        onNavigate?(.classHoldings(assetClass))
    }

    func tapSIPsSeeAll() { onNavigate?(.sipsList) }
    func tapGoalsSeeAll() { onNavigate?(.goalsList) }

    func tapSIP(_ sip: SIP) { onNavigate?(.sipDetail(sip.id)) }
    func tapGoal(_ goal: FinancialGoal) { onNavigate?(.goalDetail(goal.id)) }

    func tapLinkAccount(_ kind: WealthSheet.LinkKind) {
        onPresentSheet?(.linkFlow(kind))
    }
}
