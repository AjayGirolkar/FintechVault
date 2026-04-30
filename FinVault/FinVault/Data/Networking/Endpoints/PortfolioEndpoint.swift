import Foundation

enum PortfolioEndpoint: Endpoint {
    case snapshot
    case holdings(assetClass: AssetClass)
    case holdingDetail(id: UUID)
    case sips
    case updateSIPStatus(sipID: UUID, status: SIP.Status)
    case goals
    case upsertGoal(FinancialGoal)
    case deleteGoal(id: UUID)

    var path: String {
        switch self {
        case .snapshot:
            return "/api/v1/portfolio/snapshot"
        case .holdings(let cls):
            return "/api/v1/portfolio/holdings/\(cls.rawValue.lowercased())"
        case .holdingDetail(let id):
            return "/api/v1/portfolio/holdings/\(id)"
        case .sips:
            return "/api/v1/portfolio/sips"
        case .updateSIPStatus(let id, _):
            return "/api/v1/portfolio/sips/\(id)/status"
        case .goals:
            return "/api/v1/portfolio/goals"
        case .upsertGoal(let goal):
            return "/api/v1/portfolio/goals/\(goal.id)"
        case .deleteGoal(let id):
            return "/api/v1/portfolio/goals/\(id)"
        }
    }

    var method: HTTPMethod {
        switch self {
        case .snapshot, .holdings, .holdingDetail, .sips, .goals:
            return .get
        case .updateSIPStatus:
            return .patch
        case .upsertGoal:
            return .put
        case .deleteGoal:
            return .delete
        }
    }

    var queryItems: [URLQueryItem] { [] }

    var body: Data? {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        switch self {
        case .updateSIPStatus(_, let status):
            return try? enc.encode(status)
        case .upsertGoal(let goal):
            return try? enc.encode(goal)
        default:
            return nil
        }
    }

    var mockJSONFile: String {
        switch self {
        case .snapshot:
            return "portfolio_snapshot"
        case .holdings(let cls):
            return "holdings_\(cls.mockFileName)"
        case .holdingDetail:
            return "holding_detail"
        case .sips:
            return "sips"
        case .updateSIPStatus:
            return "sip_updated"
        case .goals:
            return "goals"
        case .upsertGoal:
            return "goal_upserted"
        case .deleteGoal:
            return "empty_response"
        }
    }
}
