import Foundation

/// Writes times the way a couple far apart reads them: in the place the photo was taken.
struct TimeWords {
    var now: Date
    var here: TimeZone
    var locale: Locale = .current

    private func format(_ date: Date, _ template: String, in zone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = zone
        formatter.setLocalizedDateFormatFromTemplate(template)
        // Apple puts a narrow space before AM and PM. A plain one matches the app's font.
        return formatter.string(from: date).replacingOccurrences(of: "\u{202F}", with: " ")
    }

    func clock(in zoneID: String) -> String {
        format(now, "jmm", in: TimeZone(identifier: zoneID) ?? here)
    }

    /// "8 AM", or "8 Uhr" in German. The hour is the same on both clocks, so no place is needed.
    func hour(_ hour: Int) -> String {
        let zone = TimeZone(secondsFromGMT: 0) ?? here
        let date = Date(timeIntervalSince1970: Double(hour) * 3600), short = format(date, "j", in: zone)
        // "08" alone doesn't read as a time.
        return short.allSatisfy(\.isNumber) ? format(date, "jmm", in: zone) : short
    }

    /// "5:29 PM" today, "Tue 1:12 PM" this week, "Dec 3" before that. All in the sender's time zone.
    func stamp(_ date: Date, zone zoneID: String) -> String {
        let zone = TimeZone(identifier: zoneID) ?? here
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        if days <= 0 { return format(date, "jmm", in: zone) }
        if days < 7 { return format(date, "EEE", in: zone) + " " + format(date, "jmm", in: zone) }
        return format(date, days < 300 ? "MMMd" : "yMMMd", in: zone)
    }

    /// Adds "there" when the sender's clock reads differently from this one.
    func stampThere(_ date: Date, zone zoneID: String) -> String {
        let stamp = stamp(date, zone: zoneID)
        guard let zone = TimeZone(identifier: zoneID),
              zone.secondsFromGMT(for: date) != here.secondsFromGMT(for: date) else { return stamp }
        return local("\(stamp) there")
    }

    /// Daylight from 6 in the morning until 6 in the evening, on that person's clock.
    func isDay(in zoneID: String) -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zoneID) ?? here
        return (6..<18).contains(calendar.component(.hour, from: now))
    }
}
