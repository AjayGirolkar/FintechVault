import Foundation

enum ProfileEndpoint: Endpoint {
    case fetchProfile
    case updateProfile(UserProfile)
    case fetchPaymentPreferences
    case updatePaymentPreferences(PaymentPreferences)
    case fetchSupportTickets
    case saveSupportTicket(SupportTicket)
    case deleteAllData
    case fetchAddresses
    case upsertAddress(Address)
    case deleteAddress(id: UUID)
    case setPrimaryAddress(id: UUID)
    case fetchBeneficiaries
    case addBeneficiary(Beneficiary)
    case updateBeneficiary(Beneficiary)
    case removeBeneficiary(id: UUID)
    case setFavouriteBeneficiary(id: UUID, isFavourite: Bool)

    var path: String {
        switch self {
        case .fetchProfile, .updateProfile:
            return "/api/v1/profile"
        case .fetchPaymentPreferences, .updatePaymentPreferences:
            return "/api/v1/profile/payment-preferences"
        case .fetchSupportTickets, .saveSupportTicket:
            return "/api/v1/profile/support-tickets"
        case .deleteAllData:
            return "/api/v1/profile/data"
        case .fetchAddresses:
            return "/api/v1/addresses"
        case .upsertAddress(let address):
            return "/api/v1/addresses/\(address.id)"
        case .deleteAddress(let id):
            return "/api/v1/addresses/\(id)"
        case .setPrimaryAddress(let id):
            return "/api/v1/addresses/\(id)/primary"
        case .fetchBeneficiaries:
            return "/api/v1/beneficiaries"
        case .addBeneficiary:
            return "/api/v1/beneficiaries"
        case .updateBeneficiary(let b):
            return "/api/v1/beneficiaries/\(b.id)"
        case .removeBeneficiary(let id):
            return "/api/v1/beneficiaries/\(id)"
        case .setFavouriteBeneficiary(let id, _):
            return "/api/v1/beneficiaries/\(id)/favourite"
        }
    }

    var method: HTTPMethod {
        switch self {
        case .fetchProfile, .fetchPaymentPreferences, .fetchSupportTickets,
             .fetchAddresses, .fetchBeneficiaries:
            return .get
        case .updateProfile, .upsertAddress, .updateBeneficiary:
            return .put
        case .saveSupportTicket, .addBeneficiary:
            return .post
        case .updatePaymentPreferences, .setPrimaryAddress, .setFavouriteBeneficiary:
            return .patch
        case .deleteAllData, .deleteAddress, .removeBeneficiary:
            return .delete
        }
    }

    var queryItems: [URLQueryItem] { [] }

    var body: Data? {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        switch self {
        case .updateProfile(let p):      return try? enc.encode(p)
        case .updatePaymentPreferences(let p): return try? enc.encode(p)
        case .saveSupportTicket(let t):  return try? enc.encode(t)
        case .upsertAddress(let a):      return try? enc.encode(a)
        case .addBeneficiary(let b):     return try? enc.encode(b)
        case .updateBeneficiary(let b):  return try? enc.encode(b)
        case .setFavouriteBeneficiary(_, let fav):
            return try? enc.encode(["isFavourite": fav])
        default:
            return nil
        }
    }

    var mockJSONFile: String {
        switch self {
        case .fetchProfile, .updateProfile:
            return "user_profile"
        case .fetchPaymentPreferences, .updatePaymentPreferences:
            return "payment_preferences"
        case .fetchSupportTickets:
            return "support_tickets"
        case .saveSupportTicket, .deleteAllData,
             .deleteAddress, .setPrimaryAddress,
             .removeBeneficiary, .setFavouriteBeneficiary:
            return "empty_response"
        case .fetchAddresses, .upsertAddress:
            return "addresses"
        case .fetchBeneficiaries, .addBeneficiary, .updateBeneficiary:
            return "beneficiaries"
        }
    }
}
