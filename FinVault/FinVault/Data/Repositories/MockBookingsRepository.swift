import Foundation

actor MockBookingsRepository: BookingsRepositorying {
    private var bookings: [TravelBooking] = []

    func bookTrain(option: TrainOption, classCode: TrainClass.Code, passengers: [TrainPassenger], sourceAccountID: UUID) async throws -> TravelBooking {
        let pnr = "PNR\(Int.random(in: 1000000...9999999))"
        guard let classInfo = option.classes.first(where: { $0.code == classCode }) else {
            throw VaultError.travel(.bookingFailed)
        }
        let totalFare = Money(amount: classInfo.fare.amount * Decimal(passengers.count))
        let booking = TravelBooking(
            id: UUID(),
            kind: .train(option, classCode: classCode, passengers: passengers, pnr: pnr),
            totalFare: totalFare,
            bookedAt: Date()
        )
        bookings.append(booking)
        return booking
    }

    func bookFlight(option: FlightOption, passengers: [FlightPassenger], sourceAccountID: UUID) async throws -> TravelBooking {
        let ref = "FV\(Int.random(in: 10000...99999))"
        let totalFare = Money(amount: option.totalFare.amount * Decimal(passengers.count))
        let booking = TravelBooking(
            id: UUID(),
            kind: .flight(option, passengers: passengers, bookingRef: ref),
            totalFare: totalFare,
            bookedAt: Date()
        )
        bookings.append(booking)
        return booking
    }

    func allBookings() async throws -> [TravelBooking] { bookings }
}
