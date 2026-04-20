import Observation
import Foundation

@Observable
@MainActor
final class NotificationsListViewModel {
    enum State: Equatable {
        case loading
        case loaded([AppNotification])
        case error(VaultError)
    }

    private(set) var state: State = .loading

    private let repository: any NotificationsRepositorying
    var onOpenDeepLink: (AppNotification.DeepLink) -> Void

    init(
        repository: any NotificationsRepositorying,
        onOpenDeepLink: @escaping (AppNotification.DeepLink) -> Void = { _ in }
    ) {
        self.repository = repository
        self.onOpenDeepLink = onOpenDeepLink
    }

    func onAppear() async {
        await reload()
    }

    func reload() async {
        state = .loading
        do {
            let notifications = try await repository.fetchAll()
            state = .loaded(notifications)
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.validation(.unknown))
        }
    }

    func markAllRead() async {
        do {
            try await repository.markAllRead()
            await reload()
        } catch { }
    }

    func tap(_ notification: AppNotification) async {
        do {
            if !notification.isRead {
                try await repository.markRead(id: notification.id)
            }
        } catch { }
        onOpenDeepLink(notification.deepLink)
    }
}
