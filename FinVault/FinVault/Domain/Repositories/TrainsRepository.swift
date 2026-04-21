import Foundation

protocol TrainsRepositorying: Sendable {
    func stations(matching query: String) async throws -> [TrainStation]
    func search(query: TrainSearchQuery) async throws -> [TrainOption]
}
