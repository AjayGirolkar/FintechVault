import Foundation

actor NotificationsStore {
    private var notifications: [AppNotification]

    init(seed: [AppNotification]) {
        self.notifications = seed
    }

    func all() -> [AppNotification] { notifications.sorted { $0.timestamp > $1.timestamp } }

    func unreadCount() -> Int { notifications.filter { !$0.isRead }.count }

    func markRead(id: UUID) {
        notifications = notifications.map { n in
            guard n.id == id else { return n }
            return AppNotification(id: n.id, title: n.title, body: n.body, timestamp: n.timestamp, isRead: true, deepLink: n.deepLink)
        }
    }

    func markAllRead() {
        notifications = notifications.map { n in
            AppNotification(id: n.id, title: n.title, body: n.body, timestamp: n.timestamp, isRead: true, deepLink: n.deepLink)
        }
    }
}

struct MockNotificationsRepository: NotificationsRepositorying {
    let store: NotificationsStore

    init(store: NotificationsStore = NotificationsStore(seed: MockNotificationsRepository.seed())) {
        self.store = store
    }

    func unreadCount() async throws -> Int {
        await store.unreadCount()
    }

    func fetchAll() async throws -> [AppNotification] {
        await store.all()
    }

    func markRead(id: UUID) async throws {
        await store.markRead(id: id)
    }

    func markAllRead() async throws {
        await store.markAllRead()
    }

    static func seed() -> [AppNotification] {
        let calendar = Calendar(identifier: .gregorian)
        let now = Date()
        func hoursAgo(_ h: Int) -> Date {
            calendar.date(byAdding: .hour, value: -h, to: now) ?? now
        }

        return [
            AppNotification(
                id: UUID(uuidString: "dddddddd-dddd-dddd-dddd-ddddddddddd1") ?? UUID(),
                title: "Payment received",
                body: "₹500 from Anita",
                timestamp: hoursAgo(2),
                isRead: false,
                deepLink: .transactions
            ),
            AppNotification(
                id: UUID(uuidString: "dddddddd-dddd-dddd-dddd-ddddddddddd2") ?? UUID(),
                title: "Bill due soon",
                body: "BESCOM bill is due in 2 days",
                timestamp: hoursAgo(5),
                isRead: false,
                deepLink: .accounts
            ),
            AppNotification(
                id: UUID(uuidString: "dddddddd-dddd-dddd-dddd-ddddddddddd3") ?? UUID(),
                title: "SIP invested",
                body: "₹5,000 invested yesterday",
                timestamp: hoursAgo(26),
                isRead: true,
                deepLink: .wealth
            )
        ]
    }
}
