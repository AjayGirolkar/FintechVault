import Observation
import Foundation

@Observable
@MainActor
final class SettingsViewModel {
    enum State: Equatable {
        case loading
        case loaded(biometry: BiometricAvailability, audit: [AuditEvent], attestation: AttestationResult)
        case error(VaultError)
    }

    private(set) var state: State = .loading
    private(set) var rotating: Bool = false
    private(set) var rotationMessage: String?

    private let unlock: any UnlockUseCasing
    private let rotateKey: any RotateKeyUseCasing
    private let auditLog: any AuditLogRepositorying
    private let appAttest: any AppAttestServicing
    private let onLogout: () -> Void

    init(
        unlock: any UnlockUseCasing,
        rotateKey: any RotateKeyUseCasing,
        auditLog: any AuditLogRepositorying,
        appAttest: any AppAttestServicing,
        onLogout: @escaping () -> Void
    ) {
        self.unlock = unlock
        self.rotateKey = rotateKey
        self.auditLog = auditLog
        self.appAttest = appAttest
        self.onLogout = onLogout
    }

    func onAppear() async {
        state = .loading
        do {
            let availability = unlock.availability()
            let events = try await auditLog.recent(limit: 20)
            let attestation = await appAttest.prepare()
            state = .loaded(biometry: availability, audit: events, attestation: attestation)
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.validation(.unknown))
        }
    }

    func rotate() async {
        guard !rotating else { return }
        rotating = true
        defer { rotating = false }
        do {
            try await rotateKey.execute()
            rotationMessage = "Key rotated and audit logged."
            Haptics.success()
            await onAppear()
        } catch let error as VaultError {
            rotationMessage = error.errorDescription
            Haptics.error()
        } catch {
            rotationMessage = "Rotation failed."
        }
    }

    func logout() {
        onLogout()
    }

    func exportAudit() -> URL? {
        guard case .loaded(_, let audit, _) = state else { return nil }
        let formatter = ISO8601DateFormatter()
        let rows = audit.map { event in
            "\(formatter.string(from: event.timestamp)),\(event.kind.rawValue),\(event.outcome.rawValue),\((event.detail ?? "").replacingOccurrences(of: ",", with: " "))"
        }
        let csv = "timestamp,kind,outcome,detail\n" + rows.joined(separator: "\n")
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("finvault-audit-\(Int(Date().timeIntervalSince1970)).csv")
        do {
            try csv.data(using: .utf8)?.write(to: tmp, options: .atomic)
            return tmp
        } catch {
            return nil
        }
    }
}
