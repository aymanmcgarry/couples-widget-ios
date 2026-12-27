import Foundation

// What the widgets say. The drawing is in Shared/WidgetViews.swift; everything decided is here, where it can be tested.

enum WidgetSize: Sendable { case small, medium, large }

/// One photo on a widget, with its words and time.
struct WidgetPicture: Equatable, Sendable {
    var photo: Photo
    var words: String
    var detail: String
    var isRight = false
}

/// The Lock Screen widget.
enum LockScreenText: Equatable, Sendable {
    /// Part of Plus: what they wrote, or nothing for a photo without words.
    case photo(words: String, partner: String, sentAt: Date)
    /// Free: what time it is where they are.
    case clock(partner: String, time: String)
    case notStarted
}

extension WidgetMoment {
    /// Two photos beside each other are part of Plus. Without it the wide widget shows theirs alone, like the small one.
    func pictures(_ size: WidgetSize, partner: String, times: TimeWords) -> [WidgetPicture] {
        guard let theirs else { return [] }
        if size == .medium, hasPlus, let mine {
            return [WidgetPicture(photo: mine, words: local("You"), detail: times.stamp(mine.sentAt, zone: mine.zone)),
                    WidgetPicture(photo: theirs, words: partner, detail: times.stamp(theirs.sentAt, zone: theirs.zone), isRight: true)]
        }
        return [WidgetPicture(photo: theirs, words: theirs.words, detail: times.stampThere(theirs.sentAt, zone: theirs.zone))]
    }

    func lockScreen(partner: String, zone: String?, isTogether: Bool, times: TimeWords) -> LockScreenText {
        if hasPlus, let theirs { return .photo(words: theirs.words, partner: partner, sentAt: theirs.sentAt) }
        if isTogether, let zone, TimeZone(identifier: zone) != nil { return .clock(partner: partner, time: times.clock(in: zone)) }
        return .notStarted
    }
}
