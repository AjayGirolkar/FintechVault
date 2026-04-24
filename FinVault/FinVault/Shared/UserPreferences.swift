import Observation
import Foundation

@Observable
@MainActor
final class UserPreferences {
    private enum Keys {
        static let hideAmounts = "userPreferences.hideAmounts"
        static let dismissedOfferIDs = "userPreferences.dismissedOfferIDs"
        static let displayName = "userPreferences.displayName"
        static let theme = "userPreferences.theme"
        static let lockTimer = "userPreferences.lockTimer"
        static let notifTransactionAlerts = "userPreferences.notif.transactionAlerts"
        static let notifPromotionalOffers = "userPreferences.notif.promotionalOffers"
        static let notifSecurityAlerts = "userPreferences.notif.securityAlerts"
        static let notifBillReminders = "userPreferences.notif.billReminders"
        static let screenshotWarning = "userPreferences.screenshotWarning"
        static let faceIDEnabled = "userPreferences.faceIDEnabled"
    }

    var hideAmounts: Bool {
        didSet { UserDefaults.standard.set(hideAmounts, forKey: Keys.hideAmounts) }
    }

    var dismissedOfferIDs: Set<UUID> {
        didSet {
            let strings = dismissedOfferIDs.map(\.uuidString)
            UserDefaults.standard.set(strings, forKey: Keys.dismissedOfferIDs)
        }
    }

    var displayName: String {
        didSet { UserDefaults.standard.set(displayName, forKey: Keys.displayName) }
    }

    var theme: AppTheme {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: Keys.theme) }
    }

    var lockTimer: LockTimer {
        didSet { UserDefaults.standard.set(lockTimer.rawValue, forKey: Keys.lockTimer) }
    }

    var notifTransactionAlerts: Bool {
        didSet { UserDefaults.standard.set(notifTransactionAlerts, forKey: Keys.notifTransactionAlerts) }
    }

    var notifPromotionalOffers: Bool {
        didSet { UserDefaults.standard.set(notifPromotionalOffers, forKey: Keys.notifPromotionalOffers) }
    }

    var notifSecurityAlerts: Bool {
        didSet { UserDefaults.standard.set(notifSecurityAlerts, forKey: Keys.notifSecurityAlerts) }
    }

    var notifBillReminders: Bool {
        didSet { UserDefaults.standard.set(notifBillReminders, forKey: Keys.notifBillReminders) }
    }

    var screenshotWarning: Bool {
        didSet { UserDefaults.standard.set(screenshotWarning, forKey: Keys.screenshotWarning) }
    }

    var faceIDEnabled: Bool {
        didSet { UserDefaults.standard.set(faceIDEnabled, forKey: Keys.faceIDEnabled) }
    }

    init(userDefaults: UserDefaults = .standard) {
        self.hideAmounts = userDefaults.bool(forKey: Keys.hideAmounts)
        self.displayName = userDefaults.string(forKey: Keys.displayName) ?? "Ajay"
        let dismissed = (userDefaults.array(forKey: Keys.dismissedOfferIDs) as? [String]) ?? []
        self.dismissedOfferIDs = Set(dismissed.compactMap(UUID.init(uuidString:)))
        let themeRaw = userDefaults.string(forKey: Keys.theme) ?? AppTheme.system.rawValue
        self.theme = AppTheme(rawValue: themeRaw) ?? .system
        let lockRaw = userDefaults.integer(forKey: Keys.lockTimer)
        self.lockTimer = LockTimer(rawValue: lockRaw) ?? .seconds30
        self.notifTransactionAlerts = userDefaults.object(forKey: Keys.notifTransactionAlerts) as? Bool ?? true
        self.notifPromotionalOffers = userDefaults.object(forKey: Keys.notifPromotionalOffers) as? Bool ?? false
        self.notifSecurityAlerts = userDefaults.object(forKey: Keys.notifSecurityAlerts) as? Bool ?? true
        self.notifBillReminders = userDefaults.object(forKey: Keys.notifBillReminders) as? Bool ?? true
        self.screenshotWarning = userDefaults.object(forKey: Keys.screenshotWarning) as? Bool ?? true
        self.faceIDEnabled = userDefaults.object(forKey: Keys.faceIDEnabled) as? Bool ?? true
    }

    func dismissOffer(id: UUID) {
        dismissedOfferIDs.insert(id)
    }
}

