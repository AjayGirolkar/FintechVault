import Observation
import SwiftUI

enum WealthRoute: Hashable {
    case classHoldings(AssetClass)
    case holdingDetail(UUID)
    case sipsList
    case sipDetail(UUID)
    case goalsList
    case goalDetail(UUID)
    case aiAnalysis
}

enum WealthSheet: Identifiable, Hashable {
    case linkFlow(LinkKind)
    case goalEditor(UUID?)
    case holdingActions(UUID)
    case finAI

    var id: String {
        switch self {
        case .linkFlow(let k):       return "linkFlow-\(k)"
        case .goalEditor(let id):    return "goalEditor-\(id?.uuidString ?? "new")"
        case .holdingActions(let id): return "holdingActions-\(id)"
        case .finAI:                 return "finAI"
        }
    }

    enum LinkKind: String, Sendable, Hashable, CaseIterable {
        case nps, epf, demat, mutualFund, gold, fd

        var displayName: String {
            switch self {
            case .nps:        return "NPS"
            case .epf:        return "EPF"
            case .demat:      return "Demat"
            case .mutualFund: return "Mutual Fund"
            case .gold:       return "Gold"
            case .fd:         return "Fixed Deposit"
            }
        }

        var idLabel: String {
            switch self {
            case .nps:        return "PRAN Number"
            case .epf:        return "UAN Number"
            case .demat:      return "Client ID"
            case .mutualFund: return "PAN Number"
            case .gold:       return "Account Number"
            case .fd:         return "Account Number"
            }
        }

        var systemImage: String {
            switch self {
            case .nps:        return "building.columns"
            case .epf:        return "briefcase"
            case .demat:      return "chart.bar"
            case .mutualFund: return "chart.pie"
            case .gold:       return "circle.hexagonpath"
            case .fd:         return "lock.doc"
            }
        }
    }
}

@Observable
@MainActor
final class WealthCoordinator {
    var path: [WealthRoute] = []
    var sheet: WealthSheet?

    private let container: AppContainer
    private let preferences: UserPreferences
    let viewModel: WealthViewModel

    init(container: AppContainer, preferences: UserPreferences) {
        self.container = container
        self.preferences = preferences
        self.viewModel = WealthViewModel(
            loadPortfolio: container.makeLoadPortfolioUseCase(),
            preferences: preferences
        )
    }

    func push(_ route: WealthRoute) { path.append(route) }
    func pop() { if !path.isEmpty { path.removeLast() } }
    func present(_ sheet: WealthSheet) { self.sheet = sheet }

    func makeClassHoldingsViewModel(assetClass: AssetClass) -> ClassHoldingsViewModel {
        ClassHoldingsViewModel(
            assetClass: assetClass,
            useCase: container.makeLoadHoldingsForClassUseCase(),
            onSelectHolding: { [weak self] id in self?.push(.holdingDetail(id)) }
        )
    }

    func makeHoldingDetailViewModel(holdingID: UUID) -> HoldingDetailViewModel {
        HoldingDetailViewModel(
            holdingID: holdingID,
            useCase: container.makeLoadHoldingDetailUseCase()
        )
    }

    func makeSIPsListViewModel() -> SIPsListViewModel {
        SIPsListViewModel(
            pauseUseCase: container.makePauseSIPUseCase(),
            resumeUseCase: container.makeResumeSIPUseCase(),
            cancelUseCase: container.makeCancelSIPUseCase(),
            sipsRepository: container.sipsRepository,
            onSelectSIP: { [weak self] id in self?.push(.sipDetail(id)) }
        )
    }

    func makeSIPDetailViewModel(sipID: UUID) -> SIPDetailViewModel {
        SIPDetailViewModel(
            sipID: sipID,
            sipsRepository: container.sipsRepository,
            pauseUseCase: container.makePauseSIPUseCase(),
            resumeUseCase: container.makeResumeSIPUseCase(),
            cancelUseCase: container.makeCancelSIPUseCase()
        )
    }

    func makeGoalsListViewModel() -> GoalsListViewModel {
        GoalsListViewModel(
            useCase: container.makeLoadGoalsUseCase(),
            onSelectGoal: { [weak self] id in self?.push(.goalDetail(id)) },
            onCreateGoal: { [weak self] in self?.present(.goalEditor(nil)) }
        )
    }

    func makeGoalDetailViewModel(goalID: UUID) -> GoalDetailViewModel {
        GoalDetailViewModel(
            goalID: goalID,
            goalsRepository: container.goalsRepository,
            deleteUseCase: container.makeDeleteGoalUseCase(),
            onEdit: { [weak self] id in self?.present(.goalEditor(id)) },
            onDeleted: { [weak self] in self?.pop() }
        )
    }

    func makeFinAIViewModel(snapshot: PortfolioSnapshot) -> FinAIViewModel {
        container.makeFinAIViewModel(snapshot: snapshot)
    }

    func makePortfolioAIAnalysisViewModel(snapshot: PortfolioSnapshot) -> PortfolioAIAnalysisViewModel {
        container.makePortfolioAIAnalysisViewModel(snapshot: snapshot)
    }

    func makeGoalEditorViewModel(goalID: UUID?) -> GoalEditorViewModel {
        GoalEditorViewModel(
            goalID: goalID,
            goalsRepository: container.goalsRepository,
            upsertUseCase: container.makeUpsertGoalUseCase(),
            onSaved: { [weak self] in self?.sheet = nil }
        )
    }

    func rootView() -> some View {
        WealthRootView(viewModel: viewModel, coordinator: self)
            .navigationDestination(for: WealthRoute.self) { route in
                switch route {
                case .classHoldings(let cls):
                    ClassHoldingsView(viewModel: self.makeClassHoldingsViewModel(assetClass: cls))
                case .holdingDetail(let id):
                    HoldingDetailView(viewModel: self.makeHoldingDetailViewModel(holdingID: id))
                case .sipsList:
                    SIPsListView(viewModel: self.makeSIPsListViewModel())
                case .sipDetail(let id):
                    SIPDetailView(viewModel: self.makeSIPDetailViewModel(sipID: id))
                case .goalsList:
                    GoalsListView(viewModel: self.makeGoalsListViewModel())
                case .goalDetail(let id):
                    GoalDetailView(viewModel: self.makeGoalDetailViewModel(goalID: id))
                case .aiAnalysis:
                    if case .loaded(let snapshot) = self.viewModel.state {
                        PortfolioAIAnalysisView(viewModel: self.makePortfolioAIAnalysisViewModel(snapshot: snapshot))
                    } else {
                        Text("Loading…")
                    }
                }
            }
            .sheet(item: Binding(get: { self.sheet }, set: { self.sheet = $0 })) { sheet in
                switch sheet {
                case .linkFlow(let kind):
                    LinkAccountSheet(kind: kind, biometric: self.container.biometricAuthenticator,
                                     auditLog: self.container.auditLogRepository) {
                        self.sheet = nil
                    }
                case .goalEditor(let id):
                    NavigationStack {
                        GoalEditorView(viewModel: self.makeGoalEditorViewModel(goalID: id))
                    }
                case .holdingActions:
                    Text("Coming soon").presentationDetents([.fraction(0.3)])
                case .finAI:
                    if case .loaded(let snapshot) = self.viewModel.state {
                        FinAIView(viewModel: self.makeFinAIViewModel(snapshot: snapshot))
                    }
                }
            }
    }
}
