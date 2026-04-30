import Foundation

enum CardsEndpoint: Endpoint {
    case list
    case cardTransactions(cardID: UUID, limit: Int)
    case pan(cardID: UUID)
    case statements(ownerID: UUID)
    case mandates
    case createMandate(NewMandateRequest)
    case revokeMandate(id: UUID)

    var path: String {
        switch self {
        case .list:
            return "/api/v1/cards"
        case .cardTransactions(let id, _):
            return "/api/v1/cards/\(id)/transactions"
        case .pan(let id):
            return "/api/v1/cards/\(id)/pan"
        case .statements(let id):
            return "/api/v1/cards/\(id)/statements"
        case .mandates:
            return "/api/v1/mandates"
        case .createMandate:
            return "/api/v1/mandates"
        case .revokeMandate(let id):
            return "/api/v1/mandates/\(id)"
        }
    }

    var method: HTTPMethod {
        switch self {
        case .list, .cardTransactions, .pan, .statements, .mandates:
            return .get
        case .createMandate:
            return .post
        case .revokeMandate:
            return .delete
        }
    }

    var queryItems: [URLQueryItem] {
        switch self {
        case .cardTransactions(_, let limit):
            return [URLQueryItem(name: "limit", value: "\(limit)")]
        default:
            return []
        }
    }

    var body: Data? {
        switch self {
        case .createMandate(let request):
            let enc = JSONEncoder()
            enc.dateEncodingStrategy = .iso8601
            return try? enc.encode(request)
        default:
            return nil
        }
    }

    var mockJSONFile: String {
        switch self {
        case .list:
            return "cards"
        case .cardTransactions(let id, _):
            return "card_transactions_\(id.uuidString.suffix(2).lowercased())"
        case .pan(let id):
            return "card_pan_\(id.uuidString.suffix(2).lowercased())"
        case .statements(let id):
            return "statements_\(id.uuidString.suffix(2).lowercased())"
        case .mandates:
            return "mandates"
        case .createMandate:
            return "mandate_created"
        case .revokeMandate:
            return "empty_response"
        }
    }
}
