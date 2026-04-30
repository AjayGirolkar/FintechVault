import Foundation

enum PaymentsEndpoint: Endpoint {
    case savedBills
    case billers(category: Biller.Category)
    case fetchBill(billerID: UUID, consumerNumber: String)
    case activeOffers(limit: Int)

    var path: String {
        switch self {
        case .savedBills:                    return "/api/v1/billers/saved"
        case .billers:                       return "/api/v1/billers"
        case .fetchBill(let id, _):          return "/api/v1/billers/\(id)/fetch"
        case .activeOffers:                  return "/api/v1/offers"
        }
    }

    var method: HTTPMethod {
        switch self {
        case .savedBills, .billers, .activeOffers: return .get
        case .fetchBill:                            return .post
        }
    }

    var queryItems: [URLQueryItem] {
        switch self {
        case .billers(let category):
            return [URLQueryItem(name: "category", value: category.rawValue)]
        case .activeOffers(let limit):
            return [URLQueryItem(name: "limit", value: "\(limit)")]
        default:
            return []
        }
    }

    var body: Data? {
        switch self {
        case .fetchBill(let billerID, let consumerNumber):
            return try? JSONEncoder().encode(FetchBillRequest(billerID: billerID.uuidString, consumerNumber: consumerNumber))
        default:
            return nil
        }
    }

    var mockJSONFile: String {
        switch self {
        case .savedBills:    return "saved_bills"
        case .billers:       return "billers"
        case .fetchBill:     return "bill_fetch_result"
        case .activeOffers:  return "offers"
        }
    }
}

private struct FetchBillRequest: Encodable {
    let billerID: String
    let consumerNumber: String
}
