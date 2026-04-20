import SwiftUI
import Charts

struct HomeTabView: View {
    @Bindable var viewModel: HomeTabViewModel
    @Environment(UserPreferences.self) private var preferences

    var body: some View {
        content
            .navigationTitle("Home")
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
            .refreshable { await viewModel.reload() }
            .accessibilityIdentifier("home.view")
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView(message: "Loading…")
        case .error(let error):
            ErrorView(error: error) { Task { await viewModel.reload() } }
        case .loaded(let snapshot):
            loaded(snapshot)
        }
    }

    private func loaded(_ snapshot: HomeSnapshot) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header(snapshot)
                hero(snapshot)
                quickActions
                accountsStrip(snapshot)
                upcomingBills(snapshot)
                recentPayees(snapshot)
                offers(snapshot)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
        }
    }

    private func header(_ snapshot: HomeSnapshot) -> some View {
        HStack(spacing: 12) {
            AvatarView(initials: snapshot.avatarInitials)
            VStack(alignment: .leading, spacing: 2) {
                Text(snapshot.greeting)
                    .font(.headline)
                    .lineLimit(1)
                Text("What’s happening today?")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            NotificationBell(unread: snapshot.unreadNotifications) {
                viewModel.tapNotifications()
            }
        }
        .padding(.top, 6)
    }

    private func hero(_ snapshot: HomeSnapshot) -> some View {
        Button(action: viewModel.tapHero) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Net worth")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                Text(netWorthText(snapshot.netWorth))
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .accessibilityIdentifier("home.netWorth")

                HStack(spacing: 10) {
                    DeltaPill(delta: snapshot.netWorthDelta, percent: snapshot.netWorthDeltaPercent, masked: preferences.hideAmounts)
                    Spacer()
                }

                if !snapshot.netWorthTrend.isEmpty {
                    Chart(snapshot.netWorthTrend, id: \.date) { point in
                        AreaMark(
                            x: .value("Date", point.date),
                            y: .value("Balance", NSDecimalNumber(decimal: point.balance.amount).doubleValue)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color.accentColor.opacity(0.30), Color.accentColor.opacity(0.03)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .interpolationMethod(.catmullRom)

                        LineMark(
                            x: .value("Date", point.date),
                            y: .value("Balance", NSDecimalNumber(decimal: point.balance.amount).doubleValue)
                        )
                        .foregroundStyle(Color.accentColor)
                        .interpolationMethod(.catmullRom)
                    }
                    .chartXAxis(.hidden)
                    .chartYAxis(.hidden)
                    .frame(height: 120)
                    .accessibilityHidden(true)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color(.secondarySystemBackground))
            )
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens Wealth tab")
    }

    private var quickActions: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Quick actions", trailing: nil)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ActionTile(title: "Scan & pay", systemImage: "qrcode.viewfinder", subtitle: nil) { viewModel.tapQuickAction(.scanAndPay) }
                    .accessibilityLabel("Scan and pay")
                ActionTile(title: "UPI ID", systemImage: "at", subtitle: nil) { viewModel.tapQuickAction(.upiID) }
                ActionTile(title: "Bank", systemImage: "building.columns", subtitle: nil) { viewModel.tapQuickAction(.bank) }
                ActionTile(title: "Contact", systemImage: "person.crop.circle", subtitle: nil) { viewModel.tapQuickAction(.contact) }
                ActionTile(title: "Recharge", systemImage: "bolt.fill", subtitle: nil) { viewModel.tapQuickAction(.recharge) }
                ActionTile(title: "Bills", systemImage: "doc.text", subtitle: nil) { viewModel.tapQuickAction(.bills) }
                ActionTile(title: "Travel", systemImage: "airplane", subtitle: nil) { viewModel.tapQuickAction(.travel) }
                ActionTile(title: "Request", systemImage: "arrow.down.circle", subtitle: nil) { viewModel.tapQuickAction(.request) }
            }
        }
    }

    private func accountsStrip(_ snapshot: HomeSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Accounts", trailing: "\(snapshot.accounts.count)")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(snapshot.accounts) { account in
                        Button {
                            viewModel.tapAccount(account.id)
                        } label: {
                            AccountCard(
                                title: account.displayName,
                                subtitle: "••\(account.accountNumberSuffix)",
                                amountText: netWorthText(account.balance),
                                systemImage: accountIcon(for: account.kind)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("home.account.\(account.accountNumberSuffix)")
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func upcomingBills(_ snapshot: HomeSnapshot) -> some View {
        Group {
            if !snapshot.upcomingBills.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Upcoming bills", trailing: nil)
                    Button {
                        if let first = snapshot.upcomingBills.first {
                            viewModel.tapUpcomingBill(first)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(snapshot.upcomingBills) { bill in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(bill.nickname ?? bill.billerName)
                                            .font(.subheadline.weight(.semibold))
                                        Text("Due \(bill.dueDate, format: .dateTime.month().day())")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text(netWorthText(bill.amountDue))
                                        .font(.subheadline.weight(.semibold))
                                        .monospacedDigit()
                                }
                                if bill.id != snapshot.upcomingBills.last?.id { Divider() }
                            }
                        }
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Color(.secondarySystemBackground))
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens Accounts tab")
                }
            }
        }
    }

    private func recentPayees(_ snapshot: HomeSnapshot) -> some View {
        Group {
            if !snapshot.recentPayees.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Recent people", trailing: nil)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(snapshot.recentPayees) { payee in
                                Button {
                                    viewModel.tapPayee(payee)
                                } label: {
                                    VStack(spacing: 8) {
                                        AvatarView(initials: initials(payee.displayName))
                                            .frame(width: 46, height: 46)
                                        Text(payee.displayName)
                                            .font(.caption)
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                            .frame(width: 64)
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Pay \(payee.displayName)")
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
    }

    private func offers(_ snapshot: HomeSnapshot) -> some View {
        Group {
            if !snapshot.offers.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Offers", trailing: nil)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(snapshot.offers) { offer in
                                OfferCard(offer: offer, onTap: { viewModel.tapOffer(offer.deepLink) }, onDismiss: { viewModel.dismissOffer(id: offer.id) })
                                    .frame(width: 260)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
    }

    private func netWorthText(_ money: Money) -> String {
        preferences.hideAmounts ? "₹••••••" : money.formatted(locale: Locale(identifier: "en_IN"))
    }

    private func accountIcon(for kind: Account.Kind) -> String {
        switch kind {
        case .checking: return "banknote"
        case .savings: return "building.columns"
        case .investment: return "chart.line.uptrend.xyaxis"
        }
    }

    private func initials(_ name: String) -> String {
        let parts = name.split(whereSeparator: \.isWhitespace).map(String.init)
        let letters = parts.prefix(2).compactMap { $0.first }.map { String($0).uppercased() }
        return letters.isEmpty ? "FV" : letters.joined()
    }
}

private struct AvatarView: View {
    let initials: String

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.accentColor.opacity(0.16))
            Text(initials)
                .font(.system(.headline, design: .rounded, weight: .bold))
                .foregroundStyle(.tint)
        }
        .frame(width: 44, height: 44)
        .accessibilityHidden(true)
    }
}

private struct NotificationBell: View {
    let unread: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                Image(systemName: "bell")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 40, height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(.secondarySystemBackground))
                    )
                if unread > 0 {
                    Text("\(min(unread, 9))")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.red))
                        .offset(x: 6, y: -6)
                        .accessibilityHidden(true)
                }
            }
        }
        .accessibilityIdentifier("home.notifications")
        .accessibilityLabel("Notifications")
        .accessibilityValue(unread > 0 ? "\(unread) unread" : "No unread notifications")
    }
}

private struct DeltaPill: View {
    let delta: Money
    let percent: Double
    let masked: Bool

    var body: some View {
        let sign = delta.isNegative ? "−" : "+"
        let percentText = String(format: "%.1f%%", abs(percent))
        let amountText = masked ? "₹••••••" : delta.formatted(locale: Locale(identifier: "en_IN"))
        let label = "\(sign)\(amountText)  •  \(sign)\(percentText)"

        Text(label)
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(Color.accentColor.opacity(0.14))
            )
            .foregroundStyle(.primary)
    }
}

private struct AccountCard: View {
    let title: String
    let subtitle: String
    let amountText: String
    let systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 30, height: 30)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.accentColor.opacity(0.14))
                    )
                Spacer()
            }
            Text(title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(amountText)
                .font(.headline.weight(.bold))
                .monospacedDigit()
        }
        .padding(14)
        .frame(width: 220, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
    }
}

private struct OfferCard: View {
    let offer: Offer
    let onTap: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(offer.title)
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Text(offer.subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    Spacer()
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 28, height: 28)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color(.tertiarySystemBackground))
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Dismiss offer")
                }

                Text(offer.ctaTitle)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        Capsule().fill(Color.accentColor.opacity(0.14))
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(.secondarySystemBackground))
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.offer.\(offer.id.uuidString)")
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        HomeTabView(viewModel: HomeTabViewModel(
            useCase: PreviewLoadHomeSnapshotUseCase(),
            preferences: UserPreferences(),
            onTapHero: {},
            onTapAccount: { _ in },
            onTapQuickAction: { _ in },
            onTapPayee: { _ in },
            onTapUpcomingBill: { _ in },
            onTapNotifications: {},
            onTapOffer: { _ in }
        ))
        .environment(UserPreferences())
    }
}
#endif

