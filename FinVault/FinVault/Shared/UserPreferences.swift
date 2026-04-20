import Observation
import Foundation

@Observable
@MainActor
final class UserPreferences {
    private enum Keys {
        static let hideAmounts = "userPreferences.hideAmounts"
        static let dismissedOfferIDs = "userPreferences.dismissedOfferIDs"
        static let displayName = "userPreferences.displayName"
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

    init(userDefaults: UserDefaults = .standard) {
        self.hideAmounts = userDefaults.bool(forKey: Keys.hideAmounts)
        self.displayName = userDefaults.string(forKey: Keys.displayName) ?? "Ajay"
        let dismissed = (userDefaults.array(forKey: Keys.dismissedOfferIDs) as? [String]) ?? []
        self.dismissedOfferIDs = Set(dismissed.compactMap(UUID.init(uuidString:)))
    }

    func dismissOffer(id: UUID) {
        dismissedOfferIDs.insert(id)
    }
}

