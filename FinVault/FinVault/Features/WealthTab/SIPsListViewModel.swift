import Observation
import Foundation
import OSLog

@Observable
@MainActor
final class SIPsListViewModel {
    enum State {
        case loading
        case empty
        case loaded([SIP])
        case error(VaultError)
    }

    private(set) var state: State = .loading
    var toastMessage: String?
    var isProcessing: Bool = false

    private let pauseUseCase: any PauseSIPUseCasing
    private let resumeUseCase: any ResumeSIPUseCasing
    private let cancelUseCase: any CancelSIPUseCasing
    private let sipsRepository: any SIPsRepositorying
    var onSelectSIP: ((UUID) -> Void)?

    init(pauseUseCase: any PauseSIPUseCasing, resumeUseCase: any ResumeSIPUseCasing,
         cancelUseCase: any CancelSIPUseCasing, sipsRepository: any SIPsRepositorying,
         onSelectSIP: ((UUID) -> Void)? = nil) {
        self.pauseUseCase = pauseUseCase
        self.resumeUseCase = resumeUseCase
        self.cancelUseCase = cancelUseCase
        self.sipsRepository = sipsRepository
        self.onSelectSIP = onSelectSIP
    }

    func onAppear() async {
        if case .loaded = state { return }
        await reload()
    }

    func reload() async {
        state = .loading
        do {
            let sips = try await sipsRepository.fetchAll()
            state = sips.isEmpty ? .empty : .loaded(sips)
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.wealth(.sipActionFailed))
        }
    }

    func tapSIP(_ id: UUID) { onSelectSIP?(id) }

    func pause(sipID: UUID) async {
        await performAction(sipID: sipID, action: { try await self.pauseUseCase.execute(sipID: sipID) },
                            successMessage: "SIP paused")
    }

    func resume(sipID: UUID) async {
        await performAction(sipID: sipID, action: { try await self.resumeUseCase.execute(sipID: sipID) },
                            successMessage: "SIP resumed")
    }

    func cancel(sipID: UUID) async {
        await performAction(sipID: sipID, action: { try await self.cancelUseCase.execute(sipID: sipID) },
                            successMessage: "SIP cancelled")
    }

    private func performAction(sipID: UUID, action: @escaping () async throws -> SIP, successMessage: String) async {
        isProcessing = true
        defer { isProcessing = false }
        do {
            let updated = try await action()
            if case .loaded(var sips) = state {
                if let idx = sips.firstIndex(where: { $0.id == sipID }) {
                    sips[idx] = updated
                    state = .loaded(sips)
                }
            }
            toastMessage = successMessage
        } catch {
            toastMessage = (error as? VaultError)?.errorDescription ?? "Action failed"
        }
    }
}
