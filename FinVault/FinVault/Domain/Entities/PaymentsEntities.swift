import Foundation

// MARK: - UPI

struct UPIPrefill: Hashable, Sendable {
    let vpa: String
    let payeeName: String?
    let amount: Money?
    let note: String?
    let transactionRef: String?
    let issuedAt: Date?
}

struct PaymentIntent: Identifiable, Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        case upi(UPIPrefill)
        case bankTransfer
        case collectRequest(fromVPA: String, amount: Money)
    }

    let id: UUID
    let kind: Kind
    let initiatedAt: Date
}

struct PaymentReceipt: Identifiable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable {
        case upiSend, upiCollect, bankTransfer, billPayment, recharge, trainBooking, flightBooking
    }

    let id: UUID
    let kind: Kind
    let amount: Money
    let counterpartyName: String
    let referenceID: String
    let note: String?
    let completedAt: Date
    let sourceAccountSuffix: String
}

// MARK: - Billers

struct Biller: Identifiable, Hashable, Codable, Sendable {
    enum Category: String, CaseIterable, Codable, Hashable, Sendable {
        case electricity, dth, gas, water, lpg, broadband, postpaid, insurance
        case creditCard, education, municipalTax, rent, subscriptions

        var displayName: String {
            switch self {
            case .electricity:   return "Electricity"
            case .dth:           return "DTH"
            case .gas:           return "Gas"
            case .water:         return "Water"
            case .lpg:           return "LPG"
            case .broadband:     return "Broadband"
            case .postpaid:      return "Postpaid"
            case .insurance:     return "Insurance"
            case .creditCard:    return "Credit Card"
            case .education:     return "Education"
            case .municipalTax:  return "Municipal Tax"
            case .rent:          return "Rent"
            case .subscriptions: return "Subscriptions"
            }
        }

        var icon: String {
            switch self {
            case .electricity:   return "bolt.fill"
            case .dth:           return "tv.fill"
            case .gas:           return "flame.fill"
            case .water:         return "drop.fill"
            case .lpg:           return "cylinder.fill"
            case .broadband:     return "wifi"
            case .postpaid:      return "phone.fill"
            case .insurance:     return "shield.fill"
            case .creditCard:    return "creditcard.fill"
            case .education:     return "graduationcap.fill"
            case .municipalTax:  return "building.columns.fill"
            case .rent:          return "house.fill"
            case .subscriptions: return "play.rectangle.fill"
            }
        }
    }

    let id: UUID
    let name: String
    let category: Category
    let icon: String
    let regions: [String]
    let requiresConsumerNumber: Bool
    let consumerNumberLabel: String
}

struct BillFetchResult: Codable, Sendable, Hashable {
    let billerID: UUID
    let billerName: String
    let consumerNumber: String
    let amount: Money
    let dueDate: Date
    let isAmountEditable: Bool
    let billID: UUID
}

// MARK: - Mobile Recharge

struct MobileOperator: Identifiable, Hashable, Sendable {
    let id: UUID
    let name: String
    let icon: String
    let prefixes: [String]
}

struct RechargePlan: Identifiable, Hashable, Sendable {
    enum Category: String, CaseIterable, Codable, Sendable {
        case popular, data, unlimited, talktime, roaming, oneTime

        var displayName: String {
            switch self {
            case .popular:   return "Popular"
            case .data:      return "Data"
            case .unlimited: return "Unlimited"
            case .talktime:  return "Talktime"
            case .roaming:   return "Roaming"
            case .oneTime:   return "One-time"
            }
        }
    }

    let id: UUID
    let operatorID: UUID
    let category: Category
    let amount: Money
    let validity: Int
    let description: String
    let dataPerDay: String?
    let callBenefit: String?
    let smsBenefit: String?
}

// MARK: - Train Booking

struct TrainStation: Identifiable, Hashable, Sendable {
    let id: UUID
    let code: String
    let name: String
    let city: String
    let state: String
}

struct TrainSearchQuery: Hashable, Sendable {
    let fromStation: TrainStation
    let toStation: TrainStation
    let date: Date
}

struct TrainClass: Hashable, Sendable {
    enum Code: String, Sendable, CaseIterable {
        case ac1 = "1A", ac2 = "2A", ac3 = "3A", sleeperClass = "SL", general = "GN"
        var displayName: String {
            switch self {
            case .ac1:           return "First AC"
            case .ac2:           return "Second AC"
            case .ac3:           return "Third AC"
            case .sleeperClass:  return "Sleeper"
            case .general:       return "General"
            }
        }
    }

    enum Availability: Sendable, Hashable {
        case available(Int)
        case waitlisted(Int)
        case notAvailable
    }

    let code: Code
    let fare: Money
    let availability: Availability
}

struct TrainOption: Identifiable, Hashable, Sendable {
    let id: UUID
    let trainNumber: String
    let trainName: String
    let departureTime: Date
    let arrivalTime: Date
    let durationMinutes: Int
    let classes: [TrainClass]
}

struct TrainPassenger: Identifiable, Hashable, Sendable {
    enum BerthPreference: String, CaseIterable, Codable, Sendable {
        case lower, middle, upper, sideUpper, sideLower, noPreference
        var displayName: String {
            switch self {
            case .lower:        return "Lower"
            case .middle:       return "Middle"
            case .upper:        return "Upper"
            case .sideUpper:    return "Side Upper"
            case .sideLower:    return "Side Lower"
            case .noPreference: return "No Preference"
            }
        }
    }

    let id: UUID
    var name: String
    var age: Int
    var berthPreference: BerthPreference
}

// MARK: - Flight Booking

struct Airport: Identifiable, Hashable, Sendable {
    let id: UUID
    let iataCode: String
    let name: String
    let city: String
    let country: String
}

struct FlightSearchQuery: Hashable, Sendable {
    enum CabinClass: String, CaseIterable, Codable, Sendable {
        case economy, premiumEconomy, business, first
        var displayName: String {
            switch self {
            case .economy:        return "Economy"
            case .premiumEconomy: return "Premium Economy"
            case .business:       return "Business"
            case .first:          return "First"
            }
        }
    }

    let origin: Airport
    let destination: Airport
    let date: Date
    let passengers: Int
    let cabinClass: CabinClass
}

struct FlightOption: Identifiable, Hashable, Sendable {
    struct Segment: Hashable, Sendable {
        let flightNumber: String
        let airline: String
        let departure: Date
        let arrival: Date
        let origin: Airport
        let destination: Airport
        let durationMinutes: Int
    }

    let id: UUID
    let segments: [Segment]
    let totalFare: Money
    let cabinClass: FlightSearchQuery.CabinClass
    let seatsLeft: Int
    var totalDurationMinutes: Int { segments.reduce(0) { $0 + $1.durationMinutes } }
}

struct FlightPassenger: Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    var age: Int
}

// MARK: - Travel Booking

struct TravelBooking: Identifiable, Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        case train(TrainOption, classCode: TrainClass.Code, passengers: [TrainPassenger], pnr: String)
        case flight(FlightOption, passengers: [FlightPassenger], bookingRef: String)
    }

    let id: UUID
    let kind: Kind
    let totalFare: Money
    let bookedAt: Date
}
