import Foundation

protocol BookingsRepositorying: Sendable {
    func bookTrain(option: TrainOption, classCode: TrainClass.Code, passengers: [TrainPassenger], sourceAccountID: UUID) async throws -> TravelBooking
    func bookFlight(option: FlightOption, passengers: [FlightPassenger], sourceAccountID: UUID) async throws -> TravelBooking
    func allBookings() async throws -> [TravelBooking]
}
