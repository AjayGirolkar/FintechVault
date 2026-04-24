import Observation
import Foundation
import os

@Observable
@MainActor
final class AddressesListViewModel {
    enum State {
        case loading
        case empty
        case loaded([Address])
        case error(VaultError)
    }

    private(set) var state: State = .loading
    private(set) var isWorking: Bool = false
    var errorAlert: VaultError?

    private let loadUseCase: any LoadProfileUseCasing
    private let addressUseCase: any UpsertAddressUseCasing
    private let onNavigate: (ProfileRoute) -> Void

    init(
        loadUseCase: any LoadProfileUseCasing,
        addressUseCase: any UpsertAddressUseCasing,
        onNavigate: @escaping (ProfileRoute) -> Void
    ) {
        self.loadUseCase = loadUseCase
        self.addressUseCase = addressUseCase
        self.onNavigate = onNavigate
    }

    func onAppear() async {
        await load()
    }

    func delete(id: UUID) async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await addressUseCase.delete(id: id)
            await load()
            Logger.ui.info("address deleted")
        } catch let e as VaultError {
            errorAlert = e
        } catch {
            errorAlert = .validation(.unknown)
        }
    }

    func setPrimary(id: UUID) async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await addressUseCase.setPrimary(id: id)
            await load()
        } catch let e as VaultError {
            errorAlert = e
        } catch {
            errorAlert = .validation(.unknown)
        }
    }

    func addNew() {
        onNavigate(.addressEditor(addressID: nil))
    }

    func edit(_ address: Address) {
        onNavigate(.addressEditor(addressID: address.id))
    }

    private func load() async {
        do {
            let snapshot = try await loadUseCase.execute()
            let addresses = snapshot.addresses
            state = addresses.isEmpty ? .empty : .loaded(addresses)
        } catch let e as VaultError {
            state = .error(e)
        } catch {
            state = .error(.validation(.unknown))
        }
    }
}
