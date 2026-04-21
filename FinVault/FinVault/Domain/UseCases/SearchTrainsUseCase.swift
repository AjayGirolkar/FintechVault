import Foundation

protocol SearchTrainsUseCasing: Sendable {
    func stations(matching query: String) async throws -> [TrainStation]
    func execute(query: TrainSearchQuery) async throws -> [TrainOption]
}

struct SearchTrainsUseCase: SearchTrainsUseCasing {
    let trainsRepository: any TrainsRepositorying

    func stations(matching query: String) async throws -> [TrainStation] {
        try await trainsRepository.stations(matching: query)
    }

    func execute(query: TrainSearchQuery) async throws -> [TrainOption] {
        let results = try await trainsRepository.search(query: query)
        if results.isEmpty { throw VaultError.travel(.noTrainsFound) }
        return results
    }
}
