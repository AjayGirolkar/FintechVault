import Foundation

enum APIError: Error, LocalizedError, Sendable {
    case invalidURL
    case httpError(statusCode: Int, data: Data)
    case decodingError(Error)
    case networkError(Error)
    case bundleResourceNotFound(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid URL"
        case .httpError(let code, _):
            return "HTTP \(code)"
        case .decodingError(let e):
            return "Decode failed: \(e.localizedDescription)"
        case .networkError(let e):
            return "Network error: \(e.localizedDescription)"
        case .bundleResourceNotFound(let name):
            return "Mock JSON not found: \(name).json"
        }
    }
}
