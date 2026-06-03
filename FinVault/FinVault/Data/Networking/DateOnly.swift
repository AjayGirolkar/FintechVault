import Foundation

/// Parses Postgres bare `date` columns (`yyyy-MM-dd`) into `Date`.
///
/// `SupabaseREST`'s shared decoder uses `.iso8601`, which rejects time-less dates.
/// DTOs decode such columns as `String` and convert through this helper.
enum DateOnly {
    static func parse(_ string: String) -> Date? {
        formatter.date(from: string)
    }

    /// Serialises a `Date` back to a Postgres bare `date` (`yyyy-MM-dd`, UTC) for write bodies.
    static func format(_ date: Date) -> String {
        formatter.string(from: date)
    }

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .iso8601)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
}
