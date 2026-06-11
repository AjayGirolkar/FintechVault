import Observation
import Foundation
import OSLog

@Observable
@MainActor
final class SpendingInsightsViewModel {
    enum State: Equatable {
        case loading
        case empty
        case loaded(SpendingInsights)
        case error(VaultError)
    }

    private(set) var state: State = .loading

    private let useCase: any LoadSpendingInsightsUseCasing

    init(useCase: any LoadSpendingInsightsUseCasing) {
        self.useCase = useCase
    }

    func onAppear() async {
        if case .loaded = state { return }
        await reload()
    }

    func reload() async {
        state = .loading
        do {
            let insights = try await useCase.execute(now: Date())
            state = insights.isEmpty ? .empty : .loaded(insights)
        } catch let error as VaultError {
            Logger.ui.error("Spending insights failed: \(error.failureReason ?? "unknown", privacy: .private)")
            state = .error(error)
        } catch {
            state = .error(.validation(.unknown))
        }
    }
}
