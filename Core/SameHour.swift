import Foundation

/// One photo from each person, taken around the same hour on their own clocks: her 8 AM next to his 8 AM,
/// even if hours passed in between.
struct HourPair: Identifiable, Equatable, Sendable {
    var mine: Photo
    var theirs: Photo
    /// The hour both are closest to, from 0 to 23.
    var hour: Int

    var id: String { theirs.id }
    /// How long after the first one the second was sent.
    var apart: TimeInterval { abs(mine.sentAt.timeIntervalSince(theirs.sentAt)) }
}

extension AppState {
    /// The newest pairs first. Uses only photos that are open to look at, and each photo once.
    func hourPairs(at now: Date) -> [HourPair] {
        guard let couple, couple.stage != .ended else { return [] }
        let open = openPhotos(at: now).prefix(Limits.pairedPhotos)
            .filter { $0.space == couple.space && ($0.check == .clear || $0.check == .uncovered) }
            .map { (photo: $0, minute: $0.minuteOfDay) }
        var mine = open.filter(\.photo.fromMe)
        var pairs: [HourPair] = []
        for theirs in open where !theirs.photo.fromMe {
            let near = mine.indices.filter {
                abs(mine[$0].photo.sentAt.timeIntervalSince(theirs.photo.sentAt)) < 24 * 3600
                    && abs(clockGap(theirs.minute, mine[$0].minute)) <= Limits.sameHour
            }
            guard let best = near.min(by: { abs(clockGap(theirs.minute, mine[$0].minute)) < abs(clockGap(theirs.minute, mine[$1].minute)) }) else { continue }
            let match = mine.remove(at: best)
            // Halfway between the two, then the nearest full hour.
            let middle = theirs.minute + clockGap(theirs.minute, match.minute) / 2
            pairs.append(HourPair(mine: match.photo, theirs: theirs.photo, hour: ((middle + 24 * 60 + 30) / 60) % 24))
        }
        return pairs
    }
}

/// Minutes from one clock time to another, the short way around midnight.
private func clockGap(_ from: Int, _ to: Int) -> Int {
    let day = 24 * 60
    return (to - from + day + day / 2) % day - day / 2
}

private extension Photo {
    /// On the clock of the person who sent it.
    var minuteOfDay: Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone) ?? .current
        let time = calendar.dateComponents([.hour, .minute], from: sentAt)
        return (time.hour ?? 0) * 60 + (time.minute ?? 0)
    }
}
