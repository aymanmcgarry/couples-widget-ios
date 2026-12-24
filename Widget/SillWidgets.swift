import SwiftUI
import WidgetKit

@main
struct SillWidgets: WidgetBundle {
    var body: some Widget {
        PhotoWidget()
        WordsWidget()
    }
}

struct Moment: TimelineEntry {
    var date: Date
    var plan: WidgetMoment
    var partner: String
    var partnerZone: String?
    var isTogether: Bool
}

struct Plan: TimelineProvider {
    /// For the Lock Screen clock, which needs a fresh entry each minute.
    var showsClock = false
    private var store: Store { .shared }

    func placeholder(in context: Context) -> Moment {
        Moment(date: .now, plan: WidgetMoment(date: .now, theirs: nil, mine: nil, hasPlus: false), partner: "", partnerZone: nil, isTogether: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (Moment) -> Void) {
        completion(moments(store.read())[0])
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Moment>) -> Void) {
        Task {
            // The app usually fetches first. If it hasn't for a while, the widget looks by itself.
            let last = store.read().lastSync ?? .distantPast
            if store.read().couple != nil, last < .now.addingTimeInterval(-10 * 60) {
                _ = await Engine(store: store, cloud: LiveCloud(), checker: AppleChecker(), caller: .widget) { Pictures.shrink($0, to: Pictures.smallSize) }.sync()
            }
            let moments = moments(store.read())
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

    private func moments(_ state: AppState) -> [Moment] {
        state.widgetPlan(from: .now).map {
            Moment(date: $0.date, plan: $0, partner: state.partnerName, partnerZone: state.couple?.partner?.zone, isTogether: state.couple?.stage == .together)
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

struct PhotoWidgetView: View {
    var moment: Moment
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let times = TimeWords(now: moment.date, here: .current)
        Group {
            if let photo = moment.plan.theirs {
                if family == .systemMedium, moment.plan.hasPlus, let mine = moment.plan.mine {
                    HStack(spacing: 0) {
                        picture(mine, words: "You", detail: times.stamp(mine.sentAt, zone: mine.zone))
                        picture(photo, words: moment.partner, detail: times.stamp(photo.sentAt, zone: photo.zone), isRight: true)
                    }
                } else {
                    picture(photo, words: photo.words, detail: times.stampThere(photo.sentAt, zone: photo.zone), size: family == .systemLarge ? 24 : 15)
                }
            } else {
                empty
            }
        }
        .widgetURL(URL(string: "sill://home"))
    }

    private func picture(_ photo: Photo, words: String, detail: String, isRight: Bool = false, size: CGFloat = 15) -> some View {
        Color.clear
            .overlay {
                if let image = UIImage(contentsOfFile: Store.shared.smallFile(photo.id).path(percentEncoded: false)) {
                    Image(uiImage: image).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFill()
                }
            }
            .overlay(alignment: .bottom) {
                VStack(alignment: isRight ? .trailing : .leading, spacing: 1) {
                    if !words.isEmpty { Text(words).font(.sans(size, .callout)).lineLimit(2) }
                    Text(detail).font(.sans(max(size * 0.7, 12), .caption, bold: false)).lineLimit(1)
                }
                .multilineTextAlignment(isRight ? .trailing : .leading)
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
                .padding(.top, 26)
                .frame(maxWidth: .infinity, alignment: isRight ? .trailing : .leading)
                .background(LinearGradient.shade)
            }
            .clipped()
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Photo from \(photo.fromMe ? "you" : photo.name). \(photo.words) \(detail)")
    }

    private var empty: some View {
        FaceToFace(left: SkyHalf(face: .man, isDay: true), right: SkyHalf(face: .woman, isDay: false, isMissing: !moment.isTogether), fill: 0.8)
            .overlay(alignment: .top) {
                Text(moment.isTogether ? "Waiting for a photo" : "Tap to start").font(.sans(14, .callout)).foregroundStyle(.white).padding(.top, 14)
            }
            .accessibilityElement()
            .accessibilityLabel(moment.isTogether ? "Waiting for a photo" : "Tap to start")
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

struct WordsWidgetView: View {
    var moment: Moment

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            if moment.plan.hasPlus, let photo = moment.plan.theirs {
                Text(photo.words.isEmpty ? "A new photo" : photo.words).font(.sans(16, .headline)).lineLimit(2)
                Text("\(moment.partner), \(photo.sentAt, format: .relative(presentation: .numeric, unitsStyle: .abbreviated))").font(.sans(13, .caption, bold: false)).lineLimit(1)
            } else if moment.isTogether, let zone = moment.partnerZone.flatMap(TimeZone.init(identifier:)) {
                Text(moment.partner).font(.sans(16, .headline)).lineLimit(1)
                Text(moment.date, style: .time).environment(\.timeZone, zone).font(.sans(15, .callout, bold: false))
            } else {
                Text(AppInfo.name).font(.sans(16, .headline))
                Text("Tap to start").font(.sans(13, .caption, bold: false))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(URL(string: "sill://home"))
        .accessibilityElement(children: .combine)
    }
}
