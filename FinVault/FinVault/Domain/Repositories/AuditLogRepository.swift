import Foundation

protocol AuditLogRepositorying: Sendable {
    func append(_ event: AuditEvent) async throws
    func recent(limit: Int) async throws -> [AuditEvent]
}
