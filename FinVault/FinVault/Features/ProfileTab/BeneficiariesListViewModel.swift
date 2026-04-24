import Observation
import Foundation
import os

@Observable
@MainActor
final class BeneficiariesListViewModel {
    enum State {
        case loading
        case empty
        case loaded([Beneficiary])
        case error(VaultError)
    }

    private(set) var state: State = .loading
    private(set) var isWorking: Bool = false
    var errorAlert: VaultError?

    private let useCase: any ManageBeneficiariesUseCasing
    private let onNavigate: (ProfileRoute) -> Void

    init(
        useCase: any ManageBeneficiariesUseCasing,
        onNavigate: @escaping (ProfileRoute) -> Void
    ) {
        self.useCase = useCase
        self.onNavigate = onNavigate
    }

    func onAppear() async {
        await load()
    }

    func delete(id: UUID) async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await useCase.remove(id: id)
            await load()
            Logger.ui.info("beneficiary removed")
        } catch let e as VaultError {
            errorAlert = e
        } catch {
            errorAlert = .validation(.unknown)
        }
    }

    func toggleFavourite(id: UUID, isFavourite: Bool) async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await useCase.setFavourite(id: id, isFavourite: isFavourite)
            await load()
        } catch let e as VaultError {
            errorAlert = e
        } catch {
            errorAlert = .validation(.unknown)
        }
    }

    func addNew() {
        onNavigate(.beneficiaryEditor(beneficiaryID: nil))
    }

    func edit(_ beneficiary: Beneficiary) {
        onNavigate(.beneficiaryEditor(beneficiaryID: beneficiary.id))
    }

    private func load() async {
        do {
            let beneficiaries = try await useCase.fetchAll()
            state = beneficiaries.isEmpty ? .empty : .loaded(beneficiaries)
        } catch let e as VaultError {
            state = .error(e)
        } catch {
            state = .error(.validation(.unknown))
        }
    }
}
