import Observation
import os
import Foundation

@Observable
@MainActor
final class RevealSensitiveFieldSheetViewModel {
    enum State {
        case authenticating
        case revealed(String)
        case failed(VaultError)
    }

    let field: SensitiveField
    private(set) var state: State = .authenticating
    private(set) var secondsRemaining: Int = 15

    private let loadUseCase: any LoadProfileUseCasing
    private let revealUseCase: any RevealSensitiveFieldUseCasing
    private let onDismiss: () -> Void
    private var countdownTask: Task<Void, Never>?

    init(
        field: SensitiveField,
        loadUseCase: any LoadProfileUseCasing,
        revealUseCase: any RevealSensitiveFieldUseCasing,
        onDismiss: @escaping () -> Void
    ) {
        self.field = field
        self.loadUseCase = loadUseCase
        self.revealUseCase = revealUseCase
        self.onDismiss = onDismiss
    }

    func onAppear() async {
        state = .authenticating
        do {
            let snapshot = try await loadUseCase.execute()
            let plaintext = try await revealUseCase.execute(field: field, profile: snapshot.profile)
            secondsRemaining = 15
            state = .revealed(plaintext)
            Logger.security.info("sensitive field revealed via sheet: \(self.field == .pan ? "pan" : "aadhaar", privacy: .public)")
            startCountdown()
        } catch let e as VaultError {
            state = .failed(e)
        } catch {
            state = .failed(.validation(.unknown))
        }
    }

    func retry() async {
        countdownTask?.cancel()
        await onAppear()
    }

    func dismiss() {
        countdownTask?.cancel()
        onDismiss()
    }

    private func startCountdown() {
        countdownTask?.cancel()
        countdownTask = Task {
            for remaining in stride(from: 14, through: 0, by: -1) {
                guard !Task.isCancelled else { return }
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                secondsRemaining = remaining
            }
            onDismiss()
        }
    }
}
