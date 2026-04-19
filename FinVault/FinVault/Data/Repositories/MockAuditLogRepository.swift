import Foundation

struct MockAuditLogRepository: AuditLogRepositorying {
    let store: SecureStoreActor

    func append(_ event: AuditEvent) async throws {
        await store.appendAudit(event)
    }

    func recent(limit: Int) async throws -> [AuditEvent] {
        await store.recentAudit(limit: limit)
    }
}
