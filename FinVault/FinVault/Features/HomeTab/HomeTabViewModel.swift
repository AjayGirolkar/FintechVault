import Observation
import Foundation
import OSLog

@Observable
@MainActor
final class HomeTabViewModel {
    enum State: Equatable {
        case loading
        case loaded(HomeSnapshot)
        case error(VaultError)
    }

    enum QuickAction: Hashable {
        case scanAndPay
        case upiID
        case bank
        case contact
        case recharge
        case bills
        case travel
        case request
    }

    private(set) var state: State = .loading

    private let useCase: any LoadHomeSnapshotUseCasing
    private let preferences: UserPreferences
    private var onTapHero: () -> Void
    private var onTapAccount: (UUID) -> Void
    private var onTapQuickAction: (QuickAction) -> Void
    private var onTapPayee: (Beneficiary) -> Void
    private var onTapUpcomingBill: (SavedBill) -> Void
    private var onTapNotifications: () -> Void
    private var onTapOffer: (Offer.DeepLink) -> Void
    private var onTapInsights: () -> Void

    init(
        useCase: any LoadHomeSnapshotUseCasing,
        preferences: UserPreferences,
        onTapHero: @escaping () -> Void = {},
        onTapAccount: @escaping (UUID) -> Void = { _ in },
        onTapQuickAction: @escaping (QuickAction) -> Void = { _ in },
        onTapPayee: @escaping (Beneficiary) -> Void = { _ in },
        onTapUpcomingBill: @escaping (SavedBill) -> Void = { _ in },
        onTapNotifications: @escaping () -> Void = {},
        onTapOffer: @escaping (Offer.DeepLink) -> Void = { _ in },
        onTapInsights: @escaping () -> Void = {}
    ) {
        self.useCase = useCase
        self.preferences = preferences
        self.onTapHero = onTapHero
        self.onTapAccount = onTapAccount
        self.onTapQuickAction = onTapQuickAction
        self.onTapPayee = onTapPayee
        self.onTapUpcomingBill = onTapUpcomingBill
        self.onTapNotifications = onTapNotifications
        self.onTapOffer = onTapOffer
        self.onTapInsights = onTapInsights
    }

    func configureRouting(
        onTapHero: @escaping () -> Void,
        onTapAccount: @escaping (UUID) -> Void,
        onTapQuickAction: @escaping (QuickAction) -> Void,
        onTapPayee: @escaping (Beneficiary) -> Void,
        onTapUpcomingBill: @escaping (SavedBill) -> Void,
        onTapNotifications: @escaping () -> Void,
        onTapOffer: @escaping (Offer.DeepLink) -> Void,
        onTapInsights: @escaping () -> Void = {}
    ) {
        self.onTapHero = onTapHero
        self.onTapAccount = onTapAccount
        self.onTapQuickAction = onTapQuickAction
        self.onTapPayee = onTapPayee
        self.onTapUpcomingBill = onTapUpcomingBill
        self.onTapNotifications = onTapNotifications
        self.onTapOffer = onTapOffer
        self.onTapInsights = onTapInsights
    }

    func onAppear() async {
        if case .loaded = state { return }
        await reload()
    }

    func reload() async {
        state = .loading
        do {
            var snapshot = try await useCase.execute(now: Date())
            snapshot = HomeSnapshot(
                greeting: personalizedGreeting(prefix: snapshot.greeting),
                avatarInitials: initials(for: preferences.displayName),
                unreadNotifications: snapshot.unreadNotifications,
                netWorth: snapshot.netWorth,
                netWorthDelta: snapshot.netWorthDelta,
                netWorthDeltaPercent: snapshot.netWorthDeltaPercent,
                netWorthTrend: snapshot.netWorthTrend,
                accounts: snapshot.accounts,
                upcomingBills: snapshot.upcomingBills,
                recentPayees: snapshot.recentPayees,
                offers: snapshot.offers.filter { !preferences.dismissedOfferIDs.contains($0.id) }
            )
            state = .loaded(snapshot)
        } catch let error as VaultError {
            Logger.ui.error("Home snapshot failed: \(error.failureReason ?? "unknown", privacy: .private)")
            state = .error(error)
        } catch {
            state = .error(.validation(.unknown))
        }
    }

    func tapHero() { onTapHero() }
    func tapAccount(_ id: UUID) { onTapAccount(id) }
    func tapQuickAction(_ action: QuickAction) { onTapQuickAction(action) }
    func tapPayee(_ beneficiary: Beneficiary) { onTapPayee(beneficiary) }
    func tapUpcomingBill(_ bill: SavedBill) { onTapUpcomingBill(bill) }
    func tapNotifications() { onTapNotifications() }
    func tapOffer(_ deepLink: Offer.DeepLink) { onTapOffer(deepLink) }
    func tapInsights() { onTapInsights() }

    func dismissOffer(id: UUID) {
        preferences.dismissOffer(id: id)
        if case .loaded(let snapshot) = state {
            state = .loaded(HomeSnapshot(
                greeting: snapshot.greeting,
                avatarInitials: snapshot.avatarInitials,
                unreadNotifications: snapshot.unreadNotifications,
                netWorth: snapshot.netWorth,
                netWorthDelta: snapshot.netWorthDelta,
                netWorthDeltaPercent: snapshot.netWorthDeltaPercent,
                netWorthTrend: snapshot.netWorthTrend,
                accounts: snapshot.accounts,
                upcomingBills: snapshot.upcomingBills,
                recentPayees: snapshot.recentPayees,
                offers: snapshot.offers.filter { $0.id != id }
            ))
        }
    }

    private func personalizedGreeting(prefix: String) -> String {
        let trimmed = preferences.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return prefix }
        return "\(prefix), \(trimmed)"
    }

    private func initials(for name: String) -> String {
        let parts = name.split(whereSeparator: \.isWhitespace).map(String.init)
        let firstTwo = parts.prefix(2)
        let letters = firstTwo.compactMap { $0.first }.map { String($0).uppercased() }
        if letters.isEmpty { return "FV" }
        return letters.joined()
    }
}
