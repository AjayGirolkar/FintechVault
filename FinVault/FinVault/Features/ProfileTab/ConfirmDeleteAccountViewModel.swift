import Observation
import os

@Observable
@MainActor
final class ConfirmDeleteAccountViewModel {
    enum State {
        case idle
        case loadingDues
        case ready(blockingDues: [String])
        case deleting
        case failed(VaultError)
    }

    private(set) var state: State = .loadingDues

    private let deleteUseCase: any DeleteAccountUseCasing
    private let onDeleted: () -> Void
    private let onDismiss: () -> Void

    init(
        deleteUseCase: any DeleteAccountUseCasing,
        onDeleted: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.deleteUseCase = deleteUseCase
        self.onDeleted = onDeleted
        self.onDismiss = onDismiss
    }

    func onAppear() async {
        state = .loadingDues
        do {
            let dues = try await deleteUseCase.fetchBlockingDues()
            state = .ready(blockingDues: dues)
        } catch {
            state = .ready(blockingDues: [])
        }
    }

    func confirmDelete() async {
        state = .deleting
        do {
            try await deleteUseCase.finalDelete()
            Logger.ui.info("account deletion confirmed via sheet")
            onDeleted()
        } catch let e as VaultError {
            state = .failed(e)
        } catch {
            state = .failed(.validation(.unknown))
        }
    }

    func dismissError() { state = .idle }
    func dismiss() { onDismiss() }
}
