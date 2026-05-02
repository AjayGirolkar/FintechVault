import Foundation
import SwiftData

/// Actor-isolated SwiftData store used exclusively as offline cache.
/// All live repositories write here on success; reads serve as fallback when offline.
actor CacheStore {
    private let container: ModelContainer
    private var context: ModelContext

    init(inMemory: Bool = false) {
        let schema = Schema([CacheEntry.self])
        let config = ModelConfiguration(
            "FinVaultCache",
            schema: schema,
            isStoredInMemoryOnly: inMemory
        )
        do {
            let c = try ModelContainer(for: schema, configurations: [config])
            container = c
            context = ModelContext(c)
            context.autosaveEnabled = false
        } catch {
            fatalError("CacheStore init failed: \(error)")
        }
    }

    func save<T: Encodable>(_ value: T, forKey key: String) throws {
        let data = try CacheCodec.encode(value)
        if let existing = try fetchEntry(key: key) {
            existing.payload = data
            existing.cachedAt = .now
        } else {
            context.insert(CacheEntry(key: key, payload: data))
        }
        try context.save()
    }

    func load<T: Decodable>(_ type: T.Type, forKey key: String) throws -> T? {
        guard let entry = try fetchEntry(key: key) else { return nil }
        return try CacheCodec.decode(T.self, from: entry.payload)
    }

    func clear(forKey key: String) throws {
        if let entry = try fetchEntry(key: key) {
            context.delete(entry)
            try context.save()
        }
    }

    private func fetchEntry(key: String) throws -> CacheEntry? {
        let k = key
        let descriptor = FetchDescriptor<CacheEntry>(
            predicate: #Predicate<CacheEntry> { $0.key == k }
        )
        return try context.fetch(descriptor).first
    }
}

// MARK: - Codec

private enum CacheCodec {
    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .secondsSince1970
        return e
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .secondsSince1970
        return d
    }()

    static func encode<T: Encodable>(_ value: T) throws -> Data {
        try encoder.encode(value)
    }

    static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        try decoder.decode(type, from: data)
    }
}

// MARK: - Offline detection

extension Error {
    var isNetworkOffline: Bool {
        guard let urlError = self as? URLError else { return false }
        return [
            URLError.notConnectedToInternet,
            URLError.networkConnectionLost,
            URLError.timedOut,
            URLError.cannotConnectToHost,
            URLError.cannotFindHost
        ].contains(urlError.code)
    }
}
