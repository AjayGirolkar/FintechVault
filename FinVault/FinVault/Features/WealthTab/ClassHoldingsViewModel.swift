import Observation
import Foundation
import OSLog

@Observable
@MainActor
final class ClassHoldingsViewModel {
    enum State {
        case loading
        case empty
        case loaded([Holding])
        case error(VaultError)
    }

    enum SortOrder: String, CaseIterable {
        case valueDesc = "Value"
        case nameAsc   = "Name"
        case dayChange = "Today's Change"
    }

    let assetClass: AssetClass
    private(set) var state: State = .loading
    var sortOrder: SortOrder = .valueDesc

    private let useCase: any LoadHoldingsForClassUseCasing
    var onSelectHolding: ((UUID) -> Void)?

    init(assetClass: AssetClass, useCase: any LoadHoldingsForClassUseCasing, onSelectHolding: ((UUID) -> Void)? = nil) {
        self.assetClass = assetClass
        self.useCase = useCase
        self.onSelectHolding = onSelectHolding
    }

    func onAppear() async {
        if case .loaded = state { return }
        await reload()
    }

    func reload() async {
        state = .loading
        do {
            let holdings = try await useCase.execute(assetClass: assetClass)
            state = holdings.isEmpty ? .empty : .loaded(sorted(holdings))
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.wealth(.portfolioLoadFailed))
        }
    }

    func applySort() {
        if case .loaded(let h) = state {
            state = .loaded(sorted(h))
        }
    }

    func tapHolding(_ id: UUID) { onSelectHolding?(id) }

    private func sorted(_ holdings: [Holding]) -> [Holding] {
        switch sortOrder {
        case .valueDesc:
            return holdings.sorted { $0.currentValue.amount > $1.currentValue.amount }
        case .nameAsc:
            return holdings.sorted { $0.name < $1.name }
        case .dayChange:
            return holdings.sorted { $0.dayDeltaPercent > $1.dayDeltaPercent }
        }
    }
}
