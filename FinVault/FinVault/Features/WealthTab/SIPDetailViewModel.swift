import Observation
import Foundation

@Observable
@MainActor
final class SIPDetailViewModel {
    enum State {
        case loading
        case loaded(SIP)
        case error(VaultError)
    }

    private(set) var state: State = .loading
    var toastMessage: String?
    var isProcessing: Bool = false

    private let sipID: UUID
    private let sipsRepository: any SIPsRepositorying
    private let pauseUseCase: any PauseSIPUseCasing
    private let resumeUseCase: any ResumeSIPUseCasing
    private let cancelUseCase: any CancelSIPUseCasing

    init(sipID: UUID, sipsRepository: any SIPsRepositorying,
         pauseUseCase: any PauseSIPUseCasing, resumeUseCase: any ResumeSIPUseCasing,
         cancelUseCase: any CancelSIPUseCasing) {
        self.sipID = sipID
        self.sipsRepository = sipsRepository
        self.pauseUseCase = pauseUseCase
        self.resumeUseCase = resumeUseCase
        self.cancelUseCase = cancelUseCase
    }

    func onAppear() async {
        if case .loaded = state { return }
        await reload()
    }

    func reload() async {
        do {
            let sip = try await sipsRepository.fetchDetail(sipID: sipID)
            state = .loaded(sip)
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.wealth(.sipActionFailed))
        }
    }

    func pause() async { await performAction { try await self.pauseUseCase.execute(sipID: self.sipID) } }
    func resume() async { await performAction { try await self.resumeUseCase.execute(sipID: self.sipID) } }
    func cancel() async { await performAction { try await self.cancelUseCase.execute(sipID: self.sipID) } }

    private func performAction(action: @escaping () async throws -> SIP) async {
        isProcessing = true
        defer { isProcessing = false }
        do {
            let updated = try await action()
            state = .loaded(updated)
        } catch {
            toastMessage = (error as? VaultError)?.errorDescription ?? "Action failed"
        }
    }
}
