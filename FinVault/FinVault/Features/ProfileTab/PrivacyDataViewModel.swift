import Observation
import Foundation
import os

@Observable
@MainActor
final class PrivacyDataViewModel {
    enum ExportState {
        case idle
        case exporting
        case exported(jobID: String)
        case failed(VaultError)
    }

    enum DeleteState {
        case idle
        case confirming
        case deleting
        case failed(VaultError)
    }

    private(set) var exportState: ExportState = .idle
    private(set) var deleteState: DeleteState = .idle
    var blockingDues: [String] = []

    private let exportUseCase: any ExportDataUseCasing
    private let deleteUseCase: any DeleteAccountUseCasing
    private let onAccountDeleted: () -> Void

    init(
        exportUseCase: any ExportDataUseCasing,
        deleteUseCase: any DeleteAccountUseCasing,
        onAccountDeleted: @escaping () -> Void
    ) {
        self.exportUseCase = exportUseCase
        self.deleteUseCase = deleteUseCase
        self.onAccountDeleted = onAccountDeleted
    }

    func requestExport() async {
        exportState = .exporting
        do {
            let jobID = try await exportUseCase.execute()
            exportState = .exported(jobID: jobID)
            Logger.ui.info("data export requested, jobID: \(jobID, privacy: .private)")
        } catch let e as VaultError {
            exportState = .failed(e)
        } catch {
            exportState = .failed(.validation(.unknown))
        }
    }

    func initiateDelete() async {
        deleteState = .confirming
        do {
            blockingDues = try await deleteUseCase.fetchBlockingDues()
        } catch {
            blockingDues = []
        }
    }

    func cancelDelete() {
        deleteState = .idle
    }

    func confirmDelete() async {
        deleteState = .deleting
        do {
            try await deleteUseCase.finalDelete()
            Logger.ui.info("account deletion confirmed")
            onAccountDeleted()
        } catch let e as VaultError {
            deleteState = .failed(e)
        } catch {
            deleteState = .failed(.validation(.unknown))
        }
    }

    func dismissExportResult() {
        exportState = .idle
    }

    func dismissDeleteError() {
        deleteState = .idle
    }
}
