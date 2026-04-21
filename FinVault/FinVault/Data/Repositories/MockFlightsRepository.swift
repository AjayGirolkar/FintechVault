import Foundation

struct MockFlightsRepository: FlightsRepositorying {
    func airports(matching query: String) async throws -> [Airport] {
        let q = query.lowercased()
        guard q.count >= 2 else { return [] }
        return Self.airports.filter {
            $0.iataCode.lowercased().contains(q) ||
            $0.name.lowercased().contains(q) ||
            $0.city.lowercased().contains(q)
        }
    }

    func search(query: FlightSearchQuery) async throws -> [FlightOption] {
        let cal = Calendar.current
        let dep: (Int, Int) -> Date = { h, m in
            cal.date(bySettingHour: h, minute: m, second: 0, of: query.date) ?? query.date
        }

        return [
            FlightOption(
                id: UUID(uuidString: "fl000001-0000-0000-0000-000000000001")!,
                segments: [FlightOption.Segment(
                    flightNumber: "6E 123",
                    airline: "IndiGo",
                    departure: dep(6, 15),
                    arrival: dep(8, 35),
                    origin: query.origin,
                    destination: query.destination,
                    durationMinutes: 140
                )],
                totalFare: Money(amount: 4_899),
                cabinClass: query.cabinClass,
                seatsLeft: 6
            ),
            FlightOption(
                id: UUID(uuidString: "fl000001-0000-0000-0000-000000000002")!,
                segments: [FlightOption.Segment(
                    flightNumber: "AI 502",
                    airline: "Air India",
                    departure: dep(10, 30),
                    arrival: dep(12, 55),
                    origin: query.origin,
                    destination: query.destination,
                    durationMinutes: 145
                )],
                totalFare: Money(amount: 6_250),
                cabinClass: query.cabinClass,
                seatsLeft: 12
            ),
            FlightOption(
                id: UUID(uuidString: "fl000001-0000-0000-0000-000000000003")!,
                segments: [FlightOption.Segment(
                    flightNumber: "SG 8142",
                    airline: "SpiceJet",
                    departure: dep(15, 45),
                    arrival: dep(18, 10),
                    origin: query.origin,
                    destination: query.destination,
                    durationMinutes: 145
                )],
                totalFare: Money(amount: 3_999),
                cabinClass: query.cabinClass,
                seatsLeft: 3
            )
        ]
    }

    static let airports: [Airport] = [
        Airport(id: UUID(uuidString: "ap000001-0000-0000-0000-000000000001")!, iataCode: "BLR", name: "Kempegowda International Airport", city: "Bengaluru", country: "India"),
        Airport(id: UUID(uuidString: "ap000001-0000-0000-0000-000000000002")!, iataCode: "DEL", name: "Indira Gandhi International Airport", city: "New Delhi", country: "India"),
        Airport(id: UUID(uuidString: "ap000001-0000-0000-0000-000000000003")!, iataCode: "BOM", name: "Chhatrapati Shivaji Maharaj International Airport", city: "Mumbai", country: "India"),
        Airport(id: UUID(uuidString: "ap000001-0000-0000-0000-000000000004")!, iataCode: "MAA", name: "Chennai International Airport", city: "Chennai", country: "India"),
        Airport(id: UUID(uuidString: "ap000001-0000-0000-0000-000000000005")!, iataCode: "CCU", name: "Netaji Subhas Chandra Bose International Airport", city: "Kolkata", country: "India"),
        Airport(id: UUID(uuidString: "ap000001-0000-0000-0000-000000000006")!, iataCode: "HYD", name: "Rajiv Gandhi International Airport", city: "Hyderabad", country: "India"),
        Airport(id: UUID(uuidString: "ap000001-0000-0000-0000-000000000007")!, iataCode: "AMD", name: "Sardar Vallabhbhai Patel International Airport", city: "Ahmedabad", country: "India"),
        Airport(id: UUID(uuidString: "ap000001-0000-0000-0000-000000000008")!, iataCode: "PNQ", name: "Pune International Airport", city: "Pune", country: "India"),
        Airport(id: UUID(uuidString: "ap000001-0000-0000-0000-000000000009")!, iataCode: "GOI", name: "Goa International Airport", city: "Goa", country: "India"),
        Airport(id: UUID(uuidString: "ap000001-0000-0000-0000-00000000000a")!, iataCode: "COK", name: "Cochin International Airport", city: "Kochi", country: "India")
    ]
}
