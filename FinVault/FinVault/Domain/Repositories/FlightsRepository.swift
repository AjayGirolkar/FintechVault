import Foundation

protocol FlightsRepositorying: Sendable {
    func airports(matching query: String) async throws -> [Airport]
    func search(query: FlightSearchQuery) async throws -> [FlightOption]
}
