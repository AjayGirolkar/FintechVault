import Observation

@Observable
@MainActor
final class AuditLogViewModel {
    enum State {
        case loading
        case empty
        case loaded([AuditEvent])
        case error(VaultError)
    }

    enum Filter: String, CaseIterable {
        case all     = "All"
        case success = "Success"
        case failure = "Failures"
        case info    = "Info"
    }

    private(set) var state: State = .loading
    var filter: Filter = .all

    private let auditLog: any AuditLogRepositorying

    init(auditLog: any AuditLogRepositorying) {
        self.auditLog = auditLog
    }

    func onAppear() async {
        state = .loading
        do {
            let events = try await auditLog.recent(limit: 200)
            state = events.isEmpty ? .empty : .loaded(events)
        } catch let e as VaultError {
            state = .error(e)
        } catch {
            state = .error(.validation(.unknown))
        }
    }

    func filtered(_ events: [AuditEvent]) -> [AuditEvent] {
        switch filter {
        case .all:     return events
        case .success: return events.filter { $0.outcome == .success }
        case .failure: return events.filter { $0.outcome == .failure }
        case .info:    return events.filter { $0.outcome == .info }
        }
    }
}
