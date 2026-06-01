import Foundation

/// PostgREST-backed notifications. Reads `public.notifications`; RLS scopes rows to `auth.uid()`.
///
/// The DB `notification_deeplink` enum labels match `AppNotification.DeepLink`'s rawValues exactly
/// (`wealth`/`transactions`/`accounts`/`profile`/`none`), so no bespoke mapping is needed.
///
/// `markRead` / `markAllRead` are mutating writes (owner UPDATE policy) and stay stubbed until
/// `SupabaseREST` gains write methods — see `BACKEND_TODO.md` § Data layer migration.
struct LiveNotificationsRepository: NotificationsRepositorying {
    private let rest: SupabaseREST

    init(rest: SupabaseREST) {
        self.rest = rest
    }

    private struct NotificationRow: Decodable {
        let id: UUID
        let title: String
        let body: String
        let deeplink: String
        let isRead: Bool
        let ts: Date
    }

    private struct IDRow: Decodable {
        let id: UUID
    }

    func fetchAll() async throws -> [AppNotification] {
        let rows: [NotificationRow] = try await rest.select(
            from: "notifications",
            query: [("select", "*"), ("order", "ts.desc")]
        )
        return rows.map { row in
            AppNotification(
                id: row.id,
                title: row.title,
                body: row.body,
                timestamp: row.ts,
                isRead: row.isRead,
                deepLink: AppNotification.DeepLink(rawValue: row.deeplink) ?? .none
            )
        }
    }

    func unreadCount() async throws -> Int {
        let rows: [IDRow] = try await rest.select(
            from: "notifications",
            query: [("select", "id"), ("is_read", "eq.false")]
        )
        return rows.count
    }

    func markRead(id: UUID) async throws {
        // Owner UPDATE — needs SupabaseREST.update / an Edge Function. Stub.
        throw NetworkError.invalidURL
    }

    func markAllRead() async throws {
        // Owner UPDATE — needs SupabaseREST.update / an Edge Function. Stub.
        throw NetworkError.invalidURL
    }
}
