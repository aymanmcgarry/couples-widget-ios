import SwiftUI
import WidgetKit

@main
struct SillWidgets: WidgetBundle {
    var body: some Widget {
        PhotoWidget()
        WordsWidget()
    }
}

struct Plan: TimelineProvider {
    /// For the Lock Screen clock, which needs a fresh entry each minute.
    var showsClock = false
    func placeholder(in context: Context) -> Moment {
        Moment(date: .now, plan: WidgetMoment(date: .now, theirs: nil, mine: nil, hasPlus: false), partner: "", partnerZone: nil, isTogether: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (Moment) -> Void) {
        completion(moments(.forWidgets())[0])
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Moment>) -> Void) {
        Task {
            // The app usually fetches first. If it hasn't for a while, the widget looks by itself.
            let real = Store.shared, last = real.read().lastSync ?? .distantPast
            if real.read().couple != nil, last < .now.addingTimeInterval(-10 * 60) {
                _ = await Engine(store: real, cloud: LiveCloud(), checker: AppleChecker(), caller: .widget) { Pictures.shrink($0, to: Pictures.smallSize) }.sync()
            }
            let moments = moments(.forWidgets())
            if showsClock, let first = moments.first, first.isTogether, !first.plan.hasPlus {
                let minute = Date(timeIntervalSince1970: (Date.now.timeIntervalSince1970 / 60).rounded(.down) * 60)
                let clock = (0..<60).map { offset -> Moment in
                    var moment = first
                    moment.date = minute.addingTimeInterval(Double(offset) * 60)
                    return moment
                }
                completion(Timeline(entries: clock, policy: .atEnd))
            } else {
                completion(Timeline(entries: moments, policy: .after(.now.addingTimeInterval(30 * 60))))
            }
        }
    }

    private func moments(_ store: Store) -> [Moment] {
        let state = store.read()
        return state.widgetPlan(from: .now).map {
            Moment(date: $0.date, plan: $0, partner: state.partnerName, partnerZone: state.couple?.partner?.zone, isTogether: state.couple?.stage == .together, store: store)
        }
    }
}

/// Small is free. Medium and large are part of Plus and show the latest photo without it.
/// No widget ever mentions Plus or a price.
struct PhotoWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "photo", provider: Plan()) { moment in
            PhotoWidgetView(moment: moment).containerBackground(for: .widget) { HStack(spacing: 0) { LinearGradient.day; LinearGradient.night } }
        }
        .configurationDisplayName("Their photo")
        .description("Their latest photo, on its own or next to yours.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

/// Apple shows Lock Screen widgets in one color, so this one shows words instead of a faded photo.
struct WordsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "words", provider: Plan(showsClock: true)) { moment in
            WordsWidgetView(moment: moment).containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName("Their words")
        .description("What they wrote, or what time it is where they are.")
        .supportedFamilies([.accessoryRectangular])
    }
}
