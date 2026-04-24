import Observation
import Foundation
import os

@Observable
@MainActor
final class AddressEditorViewModel {
    private(set) var isSaving: Bool = false
    var errorAlert: VaultError?
    private(set) var didSave: Bool = false

    var label: String = ""
    var line1: String = ""
    var line2: String = ""
    var city: String = ""
    var stateField: String = ""
    var pincode: String = ""

    private let addressID: UUID?
    private let loadUseCase: any LoadProfileUseCasing
    private let upsertUseCase: any UpsertAddressUseCasing

    var isNew: Bool { addressID == nil }

    var canSave: Bool {
        !label.trimmingCharacters(in: .whitespaces).isEmpty &&
        !line1.trimmingCharacters(in: .whitespaces).isEmpty &&
        !city.trimmingCharacters(in: .whitespaces).isEmpty &&
        !pincode.trimmingCharacters(in: .whitespaces).isEmpty
    }

    init(
        addressID: UUID?,
        loadUseCase: any LoadProfileUseCasing,
        upsertUseCase: any UpsertAddressUseCasing
    ) {
        self.addressID = addressID
        self.loadUseCase = loadUseCase
        self.upsertUseCase = upsertUseCase
    }

    func onAppear() async {
        guard let id = addressID else { return }
        do {
            let snapshot = try await loadUseCase.execute()
            guard let existing = snapshot.addresses.first(where: { $0.id == id }) else { return }
            label = existing.label
            line1 = existing.line1
            line2 = existing.line2 ?? ""
            city = existing.city
            stateField = existing.state
            pincode = existing.pincode
        } catch {
            errorAlert = .validation(.unknown)
        }
    }

    func save() async {
        guard canSave else {
            errorAlert = .validation(.missingField)
            return
        }
        let trimmed = { (s: String) in s.trimmingCharacters(in: .whitespaces) }
        let address = Address(
            id: addressID ?? UUID(),
            label: trimmed(label),
            line1: trimmed(line1),
            line2: trimmed(line2).isEmpty ? nil : trimmed(line2),
            city: trimmed(city),
            state: trimmed(stateField),
            pincode: trimmed(pincode),
            isPrimary: false
        )
        isSaving = true
        defer { isSaving = false }
        do {
            try await upsertUseCase.upsert(address: address)
            didSave = true
            Logger.ui.info("address saved id=\(address.id)")
        } catch let e as VaultError {
            errorAlert = e
        } catch {
            errorAlert = .validation(.unknown)
        }
    }
}
