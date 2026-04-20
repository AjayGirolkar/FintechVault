import SwiftUI

struct NotificationsListView: View {
    @Bindable var viewModel: NotificationsListViewModel

    var body: some View {
        content
            .navigationTitle("Notifications")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Mark all") {
                        Task { await viewModel.markAllRead() }
                    }
                }
            }
            .task { await viewModel.onAppear() }
            .accessibilityIdentifier("home.notificationsList")
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView()
        case .error(let error):
            ErrorView(error: error) { Task { await viewModel.reload() } }
        case .loaded(let items):
            if items.isEmpty {
                EmptyStateView(title: "No notifications")
            } else {
                List(items) { notification in
                    Button {
                        Task { await viewModel.tap(notification) }
                    } label: {
                        NotificationRow(notification: notification)
                    }
                    .buttonStyle(.plain)
                }
                .listStyle(.insetGrouped)
            }
        }
    }
}

private struct NotificationRow: View {
    let notification: AppNotification

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(notification.isRead ? Color.secondary.opacity(0.25) : Color.accentColor)
                .frame(width: 8, height: 8)
                .padding(.top, 6)

            VStack(alignment: .leading, spacing: 4) {
                Text(notification.title)
                    .font(.body.weight(notification.isRead ? .regular : .semibold))
                Text(notification.body)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Text(notification.timestamp, format: .relative(presentation: .named))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        NotificationsListView(viewModel: NotificationsListViewModel(
            repository: MockNotificationsRepository(),
            onOpenDeepLink: { _ in }
        ))
    }
}
#endif

