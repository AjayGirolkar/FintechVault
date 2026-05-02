import Foundation

enum AIError: LocalizedError, Equatable {
    case invalidAPIKey
    case rateLimited
    case contextTooLong
    case providerError(statusCode: Int, message: String)
    case streamInterrupted
    case networkOffline

    var errorDescription: String? {
        switch self {
        case .invalidAPIKey:                    return "AI service API key is missing or invalid."
        case .rateLimited:                      return "Too many requests. Please wait a moment."
        case .contextTooLong:                   return "Conversation too long. Starting fresh."
        case .providerError(_, let message):    return message
        case .streamInterrupted:               return "AI response was interrupted. Try again."
        case .networkOffline:                  return "No internet connection."
        }
    }

    var technicalReason: String {
        switch self {
        case .invalidAPIKey:                    return "HTTP 401 from AI provider"
        case .rateLimited:                      return "HTTP 429 from AI provider"
        case .contextTooLong:                   return "context_window_exceeded from AI provider"
        case .providerError(let code, _):       return "HTTP \(code) from AI provider"
        case .streamInterrupted:               return "AsyncThrowingStream finished with error"
        case .networkOffline:                  return "URLError.notConnectedToInternet"
        }
    }

    static func == (lhs: AIError, rhs: AIError) -> Bool {
        switch (lhs, rhs) {
        case (.invalidAPIKey, .invalidAPIKey):                  return true
        case (.rateLimited, .rateLimited):                      return true
        case (.contextTooLong, .contextTooLong):               return true
        case (.streamInterrupted, .streamInterrupted):         return true
        case (.networkOffline, .networkOffline):               return true
        case (.providerError(let l, _), .providerError(let r, _)): return l == r
        default:                                               return false
        }
    }
}
