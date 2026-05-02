import Foundation
import SwiftData

@Model
final class CacheEntry {
    @Attribute(.unique) var key: String
    var payload: Data
    var cachedAt: Date

    init(key: String, payload: Data, cachedAt: Date = .now) {
        self.key = key
        self.payload = payload
        self.cachedAt = cachedAt
    }
}
