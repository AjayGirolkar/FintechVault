import Foundation

enum JSONMockLoader {
    static func load<T: Decodable>(_ filename: String, decoder: JSONDecoder) throws -> T {
        guard let url = Bundle.main.url(forResource: filename, withExtension: "json") else {
            throw APIError.bundleResourceNotFound(filename)
        }
        do {
            let data = try Data(contentsOf: url)
            return try decoder.decode(T.self, from: data)
        } catch let error as APIError {
            throw error
        } catch {
            throw APIError.decodingError(error)
        }
    }
}
