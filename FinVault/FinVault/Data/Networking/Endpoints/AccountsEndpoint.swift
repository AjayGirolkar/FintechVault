import Foundation

enum AccountsEndpoint: Endpoint {
    case list
    case balanceHistory(accountID: UUID, days: Int)
    case netWorthHistory(days: Int)
    case applyTransfer(from: UUID, to: UUID, amount: Money)

    var path: String {
        switch self {
        case .list:
            return "/api/v1/accounts"
        case .balanceHistory(let id, _):
            return "/api/v1/accounts/\(id)/balance-history"
        case .netWorthHistory:
            return "/api/v1/accounts/net-worth-history"
        case .applyTransfer:
            return "/api/v1/accounts/transfer"
        }
    }

    var method: HTTPMethod {
        switch self {
        case .list, .balanceHistory, .netWorthHistory: return .get
        case .applyTransfer: return .post
        }
    }

    var queryItems: [URLQueryItem] {
        switch self {
        case .balanceHistory(_, let days):
            return [URLQueryItem(name: "days", value: "\(days)")]
        case .netWorthHistory(let days):
            return [URLQueryItem(name: "days", value: "\(days)")]
        default:
            return []
        }
    }

    var body: Data? {
        switch self {
        case .applyTransfer(let from, let to, let amount):
            let payload = TransferRequestBody(
                fromAccountId: from.uuidString,
                toAccountId: to.uuidString,
                amount: amount.amount.description,
                currencyCode: amount.currencyCode
            )
            return try? JSONEncoder().encode(payload)
        default:
            return nil
        }
    }

    var mockJSONFile: String {
        switch self {
        case .list:
            return "accounts"
        case .balanceHistory(let id, _):
            return "balance_history_\(id.uuidString.prefix(8).lowercased())"
        case .netWorthHistory:
            return "net_worth_history"
        case .applyTransfer:
            return "empty_response"
        }
    }
}

private struct TransferRequestBody: Encodable {
    let fromAccountId: String
    let toAccountId: String
    let amount: String
    let currencyCode: String
}
