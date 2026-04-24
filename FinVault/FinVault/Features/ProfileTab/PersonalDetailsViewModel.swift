import Observation
import os
import Foundation

@Observable
@MainActor
final class PersonalDetailsViewModel {
    enum State {
        case loading
        case loaded(UserProfile)
        case error(VaultError)
    }

    enum RevealState {
        case masked
        case revealed(String)
    }

    private(set) var state: State = .loading
    private(set) var isEditing: Bool = false
    private(set) var isWorking: Bool = false
    private(set) var panReveal: RevealState = .masked
    private(set) var aadhaarReveal: RevealState = .masked
    var errorAlert: VaultError?
    var onReveal: ((SensitiveField) -> Void)?

    var draftFullName: String = ""
    var draftDisplayName: String = ""
    var draftEmail: String = ""
    var draftPhone: String = ""

    private let loadUseCase: any LoadProfileUseCasing
    private let updateUseCase: any UpdateProfileUseCasing
    private let revealUseCase: any RevealSensitiveFieldUseCasing
    private var maskTask: Task<Void, Never>?

    init(
        loadUseCase: any LoadProfileUseCasing,
        updateUseCase: any UpdateProfileUseCasing,
        revealUseCase: any RevealSensitiveFieldUseCasing,
        onReveal: ((SensitiveField) -> Void)? = nil
    ) {
        self.loadUseCase = loadUseCase
        self.updateUseCase = updateUseCase
        self.revealUseCase = revealUseCase
        self.onReveal = onReveal
    }

    func onAppear() async {
        state = .loading
        do {
            let snapshot = try await loadUseCase.execute()
            state = .loaded(snapshot.profile)
        } catch let e as VaultError {
            state = .error(e)
        } catch {
            state = .error(.validation(.unknown))
        }
    }

    func startEdit() {
        guard case .loaded(let profile) = state else { return }
        draftFullName = profile.fullName
        draftDisplayName = profile.displayName
        draftEmail = profile.email
        draftPhone = profile.phone
        isEditing = true
    }

    func cancelEdit() {
        isEditing = false
    }

    func saveEdit() async {
        guard case .loaded(var profile) = state, isEditing else { return }
        let trimmed = { (s: String) in s.trimmingCharacters(in: .whitespaces) }
        guard !trimmed(draftFullName).isEmpty, !trimmed(draftEmail).isEmpty else {
            errorAlert = .validation(.missingField)
            return
        }
        profile.fullName = trimmed(draftFullName)
        profile.displayName = trimmed(draftDisplayName)
        profile.email = trimmed(draftEmail)
        profile.phone = trimmed(draftPhone)

        isWorking = true
        defer { isWorking = false }
        do {
            try await updateUseCase.execute(profile: profile)
            state = .loaded(profile)
            isEditing = false
            Logger.ui.info("profile edited")
        } catch let e as VaultError {
            errorAlert = e
        } catch {
            errorAlert = .validation(.unknown)
        }
    }

    func reveal(field: SensitiveField) async {
        guard case .loaded(let profile) = state, !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            let plaintext = try await revealUseCase.execute(field: field, profile: profile)
            maskTask?.cancel()
            switch field {
            case .pan:     panReveal = .revealed(plaintext)
            case .aadhaar: aadhaarReveal = .revealed(plaintext)
            }
            scheduleMask(for: field)
        } catch let e as VaultError {
            errorAlert = e
        } catch {
            errorAlert = .validation(.unknown)
        }
    }

    private func scheduleMask(for field: SensitiveField) {
        maskTask = Task {
            do { try await Task.sleep(for: .seconds(15)) } catch { return }
            switch field {
            case .pan:     panReveal = .masked
            case .aadhaar: aadhaarReveal = .masked
            }
        }
    }
}
