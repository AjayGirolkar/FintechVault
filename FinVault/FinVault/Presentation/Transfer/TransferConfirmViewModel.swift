import Observation
import Foundation

@Observable
@MainActor
final class TransferConfirmViewModel {
    enum State: Equatable {
        case ready
        case submitting
        case error(VaultError)
    }

    private(set) var state: State = .ready

    let request: TransferRequest
    let accounts: [Account]
    var onSucceeded: ((TransferReceipt) -> Void)?

    private let submit: any SubmitTransferUseCasing

    init(request: TransferRequest, accounts: [Account], submit: any SubmitTransferUseCasing) {
        self.request = request
        self.accounts = accounts
        self.submit = submit
    }

    var source: Account? { accounts.first { $0.id == request.sourceID } }
    var destination: Account? { accounts.first { $0.id == request.destinationID } }

    func submitTransfer() async {
        guard state != .submitting else { return }
        state = .submitting
        do {
            let receipt = try await submit.execute(request)
            Haptics.success()
            onSucceeded?(receipt)
        } catch let error as VaultError {
            Haptics.error()
            state = .error(error)
        } catch {
            state = .error(.validation(.unknown))
        }
    }
}
