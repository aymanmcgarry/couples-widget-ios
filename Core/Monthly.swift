import Foundation

/// A border drawn over a photo. Only its name is sent, so a phone with an older version simply shows the photo without it.
enum PhotoFrame: String, CaseIterable, Sendable {
    case firstLight, velvet, confetti, stamp, film, goldenHour

    var title: String {
        switch self {
        case .firstLight: local("First light")
        case .velvet: local("Velvet")
        case .confetti: local("Confetti")
        case .stamp: local("Stamp")
        case .film: local("Film")
        case .goldenHour: local("Golden hour")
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
        MonthlySet(year: 2027, month: 1, frame: .firstLight, theme: local("Ordinary days"), ideas: [
            local("The first thing you see this morning"), local("What’s on your desk right now"), local("Your way to work or school"), local("The coffee you’d hand them"),
            local("The view from your window"), local("Your shoes, wherever they are"), local("The messiest corner at home"), local("The last thing you do today"),
            local("Something you walk past every day"), local("Your face, no fixing your hair"),
        ]),
        MonthlySet(year: 2027, month: 2, frame: .velvet, theme: local("Close to you"), ideas: [
            local("Something they gave you"), local("A place you’ve been together"), local("The song playing right now"), local("Your handwriting, saying hello"),
            local("What you’d cook them tonight"), local("The side of the bed that’s theirs"), local("Something that smells like home"), local("A page from what you’re reading"),
            local("The thing that made you think of them"), local("Your best smile, held for three seconds"),
        ]),
        MonthlySet(year: 2027, month: 3, frame: .confetti, theme: local("Look outside"), ideas: [
            local("The sky, straight up"), local("The first green thing you find"), local("Your shadow"), local("A door in a color you like"), local("A puddle and what’s in it"),
            local("The best tree on your street"), local("A dog you met today"), local("The moon, even if it’s blurry"), local("Your street with nobody on it"), local("Something growing where it shouldn’t"),
        ]),
        MonthlySet(year: 2027, month: 4, frame: .stamp, theme: local("Little trips"), ideas: [
            local("Where you’d take them first"), local("A sign that made you laugh"), local("The seat next to you"), local("A menu they’d argue about"), local("The oldest building nearby"),
            local("A road that goes somewhere good"), local("What you packed today"), local("The best thing in a shop window"), local("A map with your finger on it"), local("The end of the line"),
        ]),
        MonthlySet(year: 2027, month: 5, frame: .film, theme: local("In the kitchen"), ideas: [
            local("Your plate, before the first bite"), local("Your plate, after the last one"), local("The snack nobody knows about"), local("What’s inside your fridge"),
            local("Something you burned"), local("A recipe worth learning"), local("The mug you always pick"), local("Fruit, arranged like a painting"), local("Dinner for one, done properly"), local("The thing you’re craving"),
        ]),
        MonthlySet(year: 2027, month: 6, frame: .goldenHour, theme: local("Long evenings"), ideas: [
            local("The sun going down"), local("Gold light on something plain"), local("What you’re wearing tonight"), local("Your street after dark"), local("Friends they should know"),
            local("A table outside"), local("The last light in the kitchen"), local("Something cold to drink"), local("Your view from the couch"), local("Goodnight, in one photo"),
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
