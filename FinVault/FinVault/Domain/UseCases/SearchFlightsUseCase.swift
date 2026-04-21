import Foundation

protocol SearchFlightsUseCasing: Sendable {
    func airports(matching query: String) async throws -> [Airport]
    func execute(query: FlightSearchQuery) async throws -> [FlightOption]
}

struct SearchFlightsUseCase: SearchFlightsUseCasing {
    let flightsRepository: any FlightsRepositorying

    func airports(matching query: String) async throws -> [Airport] {
        try await flightsRepository.airports(matching: query)
    }

    func execute(query: FlightSearchQuery) async throws -> [FlightOption] {
        let results = try await flightsRepository.search(query: query)
        if results.isEmpty { throw VaultError.travel(.noFlightsFound) }
        return results
    }
}
