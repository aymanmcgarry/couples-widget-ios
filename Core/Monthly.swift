import Foundation

/// A border drawn over a photo. Only its name is sent, so a phone with an older version simply shows the photo without it.
enum PhotoFrame: String, CaseIterable, Sendable {
    case firstLight, velvet, confetti, stamp, film, goldenHour

    var title: String {
        switch self {
        case .firstLight: "First light"
        case .velvet: "Velvet"
        case .confetti: "Confetti"
        case .stamp: "Stamp"
        case .film: "Film"
        case .goldenHour: "Golden hour"
        }
    }
}

/// What Plus adds in one month: a frame and ten photo ideas.
struct MonthlySet: Identifiable, Sendable {
    /// A calendar month, not a moment, so it never shifts for someone who travels.
    var year: Int
    var month: Int
    var frame: PhotoFrame
    var theme: String
    var ideas: [String]

    var id: Int { year * 12 + month - 1 }

    /// "January", or "January 2028" when that isn't this year.
    func name(now: Date, zone: TimeZone, locale: Locale = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let middle = calendar.date(from: DateComponents(year: year, month: month, day: 15, hour: 12)) ?? now
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = zone
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate(calendar.component(.year, from: now) == year ? "LLLL" : "LLLL y")
        return formatter.string(from: middle)
    }
}

/// Everything here ships inside the app. Each update adds six more months; scripts/preflight.sh checks that enough are left.
enum Monthly {
    static let sets = [
        MonthlySet(year: 2027, month: 1, frame: .firstLight, theme: "Ordinary days", ideas: [
            "The first thing you see this morning", "What’s on your desk right now", "Your way to work or school", "The coffee you’d hand them",
            "The view from your window", "Your shoes, wherever they are", "The messiest corner at home", "The last thing you do today",
            "Something you walk past every day", "Your face, no fixing your hair",
        ]),
        MonthlySet(year: 2027, month: 2, frame: .velvet, theme: "Close to you", ideas: [
            "Something they gave you", "A place you’ve been together", "The song playing right now", "Your handwriting, saying hello",
            "What you’d cook them tonight", "The side of the bed that’s theirs", "Something that smells like home", "A page from what you’re reading",
            "The thing that made you think of them", "Your best smile, held for three seconds",
        ]),
        MonthlySet(year: 2027, month: 3, frame: .confetti, theme: "Look outside", ideas: [
            "The sky, straight up", "The first green thing you find", "Your shadow", "A door in a color you like", "A puddle and what’s in it",
            "The best tree on your street", "A dog you met today", "The moon, even if it’s blurry", "Your street with nobody on it", "Something growing where it shouldn’t",
        ]),
        MonthlySet(year: 2027, month: 4, frame: .stamp, theme: "Little trips", ideas: [
            "Where you’d take them first", "A sign that made you laugh", "The seat next to you", "A menu they’d argue about", "The oldest building nearby",
            "A road that goes somewhere good", "What you packed today", "The best thing in a shop window", "A map with your finger on it", "The end of the line",
        ]),
        MonthlySet(year: 2027, month: 5, frame: .film, theme: "In the kitchen", ideas: [
            "Your plate, before the first bite", "Your plate, after the last one", "The snack nobody knows about", "What’s inside your fridge",
            "Something you burned", "A recipe worth learning", "The mug you always pick", "Fruit, arranged like a painting", "Dinner for one, done properly", "The thing you’re craving",
        ]),
        MonthlySet(year: 2027, month: 6, frame: .goldenHour, theme: "Long evenings", ideas: [
            "The sun going down", "Gold light on something plain", "What you’re wearing tonight", "Your street after dark", "Friends they should know",
            "A table outside", "The last light in the kitchen", "Something cold to drink", "Your view from the couch", "Goodnight, in one photo",
        ]),
    ]

    /// Everything that has come out so far, newest first. The first set is there from day one.
    static func out(at now: Date, in zone: TimeZone) -> [MonthlySet] {
        let today = month(of: now, in: zone)
        return sets.enumerated().filter { $0.offset == 0 || $0.element.id <= today }.map(\.element).reversed()
    }

    static func coming(at now: Date, in zone: TimeZone) -> [MonthlySet] {
        let latest = out(at: now, in: zone).first?.id ?? 0
        return sets.filter { $0.id > latest }
    }

    private static func month(of date: Date, in zone: TimeZone) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.component(.year, from: date) * 12 + calendar.component(.month, from: date) - 1
    }
}
