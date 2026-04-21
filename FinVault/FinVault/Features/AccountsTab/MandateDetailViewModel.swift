import Observation
import Foundation

@Observable
@MainActor
final class MandateDetailViewModel {
    enum State: Equatable {
        case loading
        case loaded(AutopayMandate)
        case error(VaultError)
    }

    private(set) var state: State = .loading
    private(set) var isRevoking: Bool = false
    var revokeError: VaultError?
    var didRevoke: Bool = false

    private let mandateID: UUID
    private let repository: any MandatesRepositorying
    private let revokeUseCase: any RevokeAutopayMandateUseCasing

    init(
        mandateID: UUID,
        repository: any MandatesRepositorying,
        revokeUseCase: any RevokeAutopayMandateUseCasing
    ) {
        self.mandateID = mandateID
        self.repository = repository
        self.revokeUseCase = revokeUseCase
    }

    func onAppear() async {
        if case .loaded = state { return }
        await reload()
    }

    func reload() async {
        state = .loading
        do {
            guard let mandate = try await repository.fetchDetail(id: mandateID) else {
                state = .error(.accounts(.mandateNotFound))
                return
            }
            state = .loaded(mandate)
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.validation(.unknown))
        }
    }

    func revokeMandate() async {
        guard case .loaded(let mandate) = state, mandate.status == .active else { return }
        revokeError = nil
        isRevoking = true
        defer { isRevoking = false }
        do {
            try await revokeUseCase.execute(mandateID: mandateID)
            didRevoke = true
            await reload()
        } catch VaultError.biometric(.userCancelled) {
            // silent
        } catch let error as VaultError {
            revokeError = error
        } catch {
            revokeError = .accounts(.mandateRevokeFailed)
        }
    }
}
