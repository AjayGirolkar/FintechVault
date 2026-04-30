import Foundation

struct Offer: Identifiable, Codable, Sendable, Equatable {
    enum DeepLink: String, Codable, Sendable, Equatable, Hashable {
        case wealth
        case transactions
        case accounts
        case profile
    }

    let id: UUID
    let title: String
    let subtitle: String
    let ctaTitle: String
    let deepLink: DeepLink
}

