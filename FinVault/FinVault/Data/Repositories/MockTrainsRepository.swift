import Foundation

struct MockTrainsRepository: TrainsRepositorying {
    func stations(matching query: String) async throws -> [TrainStation] {
        let q = query.lowercased()
        guard q.count >= 2 else { return [] }
        return Self.stations.filter {
            $0.name.lowercased().contains(q) ||
            $0.code.lowercased().contains(q) ||
            $0.city.lowercased().contains(q)
        }
    }

    func search(query: TrainSearchQuery) async throws -> [TrainOption] {
        let cal = Calendar.current
        let hour: (Int, Int) -> Date = { h, m in
            cal.date(bySettingHour: h, minute: m, second: 0, of: query.date) ?? query.date
        }
        let nextDay: (Int, Int) -> Date = { h, m in
            let d = cal.date(byAdding: .day, value: 1, to: query.date) ?? query.date
            return cal.date(bySettingHour: h, minute: m, second: 0, of: d) ?? d
        }

        return [
            TrainOption(
                id: UUID(uuidString: "tr000001-0000-0000-0000-000000000001")!,
                trainNumber: "12627",
                trainName: "Karnataka Express",
                departureTime: hour(19, 20),
                arrivalTime: nextDay(6, 40),
                durationMinutes: 680,
                classes: [
                    TrainClass(code: .ac3, fare: Money(amount: 1_850), availability: .available(4)),
                    TrainClass(code: .ac2, fare: Money(amount: 2_650), availability: .waitlisted(14)),
                    TrainClass(code: .sleeperClass, fare: Money(amount: 720), availability: .available(42))
                ]
            ),
            TrainOption(
                id: UUID(uuidString: "tr000001-0000-0000-0000-000000000002")!,
                trainNumber: "12649",
                trainName: "Sampark Kranti Express",
                departureTime: hour(8, 0),
                arrivalTime: nextDay(4, 30),
                durationMinutes: 1230,
                classes: [
                    TrainClass(code: .ac3, fare: Money(amount: 1_920), availability: .available(12)),
                    TrainClass(code: .sleeperClass, fare: Money(amount: 760), availability: .available(88))
                ]
            ),
            TrainOption(
                id: UUID(uuidString: "tr000001-0000-0000-0000-000000000003")!,
                trainNumber: "22691",
                trainName: "Rajdhani Express",
                departureTime: hour(20, 0),
                arrivalTime: nextDay(5, 55),
                durationMinutes: 595,
                classes: [
                    TrainClass(code: .ac1, fare: Money(amount: 4_870), availability: .available(2)),
                    TrainClass(code: .ac2, fare: Money(amount: 2_920), availability: .available(8)),
                    TrainClass(code: .ac3, fare: Money(amount: 2_040), availability: .available(18))
                ]
            )
        ]
    }

    static let stations: [TrainStation] = [
        TrainStation(id: UUID(uuidString: "st000001-0000-0000-0000-000000000001")!, code: "SBC", name: "Krantivira Sangolli Rayanna", city: "Bengaluru", state: "Karnataka"),
        TrainStation(id: UUID(uuidString: "st000001-0000-0000-0000-000000000002")!, code: "NDLS", name: "New Delhi", city: "New Delhi", state: "Delhi"),
        TrainStation(id: UUID(uuidString: "st000001-0000-0000-0000-000000000003")!, code: "CSTM", name: "Chhatrapati Shivaji Maharaj Terminus", city: "Mumbai", state: "Maharashtra"),
        TrainStation(id: UUID(uuidString: "st000001-0000-0000-0000-000000000004")!, code: "MAS", name: "Chennai Central", city: "Chennai", state: "Tamil Nadu"),
        TrainStation(id: UUID(uuidString: "st000001-0000-0000-0000-000000000005")!, code: "HWH", name: "Howrah Junction", city: "Kolkata", state: "West Bengal"),
        TrainStation(id: UUID(uuidString: "st000001-0000-0000-0000-000000000006")!, code: "SC", name: "Secunderabad Junction", city: "Hyderabad", state: "Telangana"),
        TrainStation(id: UUID(uuidString: "st000001-0000-0000-0000-000000000007")!, code: "ADI", name: "Ahmedabad Junction", city: "Ahmedabad", state: "Gujarat"),
        TrainStation(id: UUID(uuidString: "st000001-0000-0000-0000-000000000008")!, code: "JP", name: "Jaipur Junction", city: "Jaipur", state: "Rajasthan"),
        TrainStation(id: UUID(uuidString: "st000001-0000-0000-0000-000000000009")!, code: "LKO", name: "Lucknow Charbagh", city: "Lucknow", state: "Uttar Pradesh"),
        TrainStation(id: UUID(uuidString: "st000001-0000-0000-0000-00000000000a")!, code: "PUNE", name: "Pune Junction", city: "Pune", state: "Maharashtra")
    ]
}
