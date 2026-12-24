import Foundation

/// What a widget shows from a moment on.
struct WidgetMoment: Equatable, Sendable {
    var date: Date
    var theirs: Photo?
    var mine: Photo?
    var hasPlus: Bool
    var isReplay = false
}

extension AppState {
    /// Photos from the current partner that may appear on a widget. Flagged and unchecked ones never do.
    var widgetPhotos: [Photo] {
        guard let couple, couple.stage == .together else { return [] }
        return album.filter { !$0.fromMe && $0.space == couple.space && $0.check == .clear }
    }

    /// The next day of widget changes. New photos replace this plan as soon as they arrive.
    func widgetPlan(from now: Date) -> [WidgetMoment] {
        let theirs = widgetPhotos
        // Their own latest photo shows only next to a partner, so a stopped widget goes back to empty.
        let mine = couple?.stage == .together ? latestFromMe : nil
        let plus = hasPlus(at: now)
        var plan = [WidgetMoment(date: now, theirs: theirs.first, mine: mine, hasPlus: plus)]

        if plus, replay, theirs.count > 1, let latest = theirs.first {
            let older = Array(theirs.dropFirst())
            let start = max(now, latest.sentAt.addingTimeInterval(Limits.replayAfter))
            // Fixed six-hour slots, so opening the app doesn't shuffle the widget.
            var slot = Int((start.timeIntervalSince1970 / Limits.replayStep).rounded(.down))
            if start > now { slot += 1 }
            for step in 0..<4 {
                let number = slot + step
                let date = max(now, Date(timeIntervalSince1970: Double(number) * Limits.replayStep))
                guard date < now.addingTimeInterval(Limits.replayAfter) else { break }
                // Every other slot goes back to the latest photo.
                let isReplay = number % 2 != 0
                let photo = isReplay ? older[(number / 2) % older.count] : latest
                let moment = WidgetMoment(date: date, theirs: photo, mine: mine, hasPlus: true, isReplay: isReplay)
                if date == now { plan = [moment] } else { plan.append(moment) }
            }
        }

        // The moment Plus runs out, the Plus widgets go back to the latest photo.
        let ends = [myPlusUntil, couple?.partner?.plusUntil].compactMap { $0 }.max()
        if plus, let ends, ends < now.addingTimeInterval(Limits.replayAfter) {
            plan.removeAll { $0.date >= ends }
            plan.append(WidgetMoment(date: ends, theirs: theirs.first, mine: mine, hasPlus: false))
        }
        return plan
    }
}
