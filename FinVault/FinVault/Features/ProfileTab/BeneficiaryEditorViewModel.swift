import Observation
import Foundation
import os

@Observable
@MainActor
final class BeneficiaryEditorViewModel {
    private(set) var isSaving: Bool = false
    var errorAlert: VaultError?
    private(set) var didSave: Bool = false

    var displayName: String = ""
    var vpa: String = ""
    var bankName: String = ""
    var ifsc: String = ""

    private let beneficiaryID: UUID?
    private let useCase: any ManageBeneficiariesUseCasing

    var isNew: Bool { beneficiaryID == nil }

    var canSave: Bool {
        !displayName.trimmingCharacters(in: .whitespaces).isEmpty &&
        !vpa.trimmingCharacters(in: .whitespaces).isEmpty
    }

    init(beneficiaryID: UUID?, useCase: any ManageBeneficiariesUseCasing) {
        self.beneficiaryID = beneficiaryID
        self.useCase = useCase
    }

    func onAppear() async {
        guard let id = beneficiaryID else { return }
        do {
            let all = try await useCase.fetchAll()
            guard let existing = all.first(where: { $0.id == id }) else { return }
            displayName = existing.displayName
            vpa = existing.vpa ?? ""
            bankName = existing.bankName ?? ""
            ifsc = existing.ifsc ?? ""
        } catch {
            errorAlert = .validation(.unknown)
        }
    }

    func save() async {
        guard canSave else {
            errorAlert = .validation(.missingField)
            return
        }
        let trim = { (s: String) in s.trimmingCharacters(in: .whitespaces) }
        isSaving = true
        defer { isSaving = false }
        do {
            if let id = beneficiaryID {
                let updated = Beneficiary(
                    id: id,
                    displayName: trim(displayName),
                    vpa: trim(vpa),
                    bankName: trim(bankName).isEmpty ? nil : trim(bankName),
                    ifsc: trim(ifsc).isEmpty ? nil : trim(ifsc)
                )
                try await useCase.update(updated)
                Logger.ui.info("beneficiary updated id=\(id)")
            } else {
                _ = try await useCase.add(
                    displayName: trim(displayName),
                    vpa: trim(vpa),
                    bankName: trim(bankName).isEmpty ? nil : trim(bankName),
                    ifsc: trim(ifsc).isEmpty ? nil : trim(ifsc)
                )
                Logger.ui.info("beneficiary added")
            }
            didSave = true
        } catch let e as VaultError {
            errorAlert = e
        } catch {
            errorAlert = .validation(.unknown)
        }
    }
}
