import Foundation

enum TransactionsEndpoint: Endpoint {
    case list(accountID: UUID, limit: Int)
    case append(transaction: Transaction)

    var path: String {
        switch self {
        case .list(let id, _):
            return "/api/v1/accounts/\(id)/transactions"
        case .append(let tx):
            return "/api/v1/accounts/\(tx.accountID)/transactions"
        }
    }

    var method: HTTPMethod {
        switch self {
        case .list:   return .get
        case .append: return .post
        }
    }

    var queryItems: [URLQueryItem] {
        switch self {
        case .list(_, let limit):
            return [URLQueryItem(name: "limit", value: "\(limit)")]
        case .append:
            return []
        }
    }

    var body: Data? {
        switch self {
        case .list:
            return nil
        case .append(let tx):
            let enc = JSONEncoder()
            enc.dateEncodingStrategy = .iso8601
            return try? enc.encode(tx)
        }
    }

    var mockJSONFile: String {
        switch self {
        case .list(let id, _):
            return "transactions_\(id.uuidString.prefix(8).lowercased())"
        case .append:
            return "empty_response"
        }
    }
}
