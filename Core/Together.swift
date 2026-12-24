import Foundation

/// "Together since": a day on the calendar, not a moment. It is kept as "2024-02-14", so it stays the same day in every time zone.
enum Together {
    private static func calendar(_ zone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    static func text(_ date: Date, in zone: TimeZone) -> String {
        let day = calendar(zone).dateComponents([.year, .month, .day], from: date)
        func digits(_ number: Int?, _ count: Int) -> String {
            let text = String(number ?? 0)
            return String(repeating: "0", count: max(count - text.count, 0)) + text
        }
        return [digits(day.year, 4), digits(day.month, 2), digits(day.day, 2)].joined(separator: "-")
    }

    /// Noon on that day. Nil for anything that isn't a real day.
    static func date(_ text: String, in zone: TimeZone) -> Date? {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false).map { Int($0) }
        guard parts.count == 3, let year = parts[0], let month = parts[1], let day = parts[2],
              let date = calendar(zone).date(from: DateComponents(year: year, month: month, day: day, hour: 12)),
              self.text(date, in: zone) == text else { return nil }
        return date
    }

    /// Whole days since then, 0 on the day itself. Someone further east can pick a day that hasn't started here yet, which counts as today.
    static func days(since text: String, now: Date, in zone: TimeZone) -> Int? {
        guard let start = date(text, in: zone) else { return nil }
        let calendar = calendar(zone)
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: now)).day.map { max($0, 0) }
    }
}

/// The date as it arrives from iCloud.
struct ArrivedSince: Equatable, Sendable {
    /// Nil once someone removed it.
    var day: String?
}

extension AppState {
    /// Either person can set, change or remove the date for both.
    mutating func setSince(_ day: String?) {
        guard couple?.stage == .together, couple?.since != day else { return }
        couple?.since = day
        couple?.sinceIsWaiting = true
    }
}
