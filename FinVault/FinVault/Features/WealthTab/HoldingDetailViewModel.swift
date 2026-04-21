import Observation
import Foundation
import OSLog

@Observable
@MainActor
final class HoldingDetailViewModel {
    enum State {
        case loading
        case loaded(HoldingDetail)
        case error(VaultError)
    }

    enum Period: String, CaseIterable {
        case oneWeek  = "1W"
        case oneMonth = "1M"
        case threeMonths = "3M"
        case sixMonths = "6M"
        case oneYear   = "1Y"

        var days: Int {
            switch self {
            case .oneWeek:    return 7
            case .oneMonth:   return 30
            case .threeMonths: return 90
            case .sixMonths:  return 180
            case .oneYear:    return 365
            }
        }
    }

    private(set) var state: State = .loading
    var selectedPeriod: Period = .threeMonths
    var scrubIndex: Int? = nil

    private let holdingID: UUID
    private let useCase: any LoadHoldingDetailUseCasing

    init(holdingID: UUID, useCase: any LoadHoldingDetailUseCasing) {
        self.holdingID = holdingID
        self.useCase = useCase
    }

    func onAppear() async {
        if case .loaded = state { return }
        await reload()
    }

    func reload() async {
        state = .loading
        do {
            let detail = try await useCase.execute(holdingID: holdingID)
            state = .loaded(detail)
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.wealth(.holdingNotFound))
        }
    }

    func filteredHistory(_ history: [PricePoint]) -> [PricePoint] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -selectedPeriod.days, to: Date()) ?? Date()
        return history.filter { $0.date >= cutoff }
    }
}
