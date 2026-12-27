import SwiftUI
import WidgetKit

// What the widgets draw. It is here, not in Widget/, so the tests can draw it too.
//
// With the Clear and Tinted Home Screen looks, iOS paints everything in a widget white, except images marked
// .fullColor. So every picture carries that mark, the shade behind words is a picture, and painted skies are left out.

struct Moment: TimelineEntry {
    var date: Date
    var plan: WidgetMoment
    var partner: String
    var partnerZone: String?
    var isTogether: Bool
    /// Where the photos are.
    var store = Store.shared
}

struct PhotoWidgetView: View {
    var moment: Moment
    /// Only the tests set this, to draw a size without a Home Screen.
    var drawnAs: WidgetFamily?
    @Environment(\.widgetFamily) private var placedAs
    @Environment(\.widgetRenderingMode) private var look

    private var family: WidgetFamily { drawnAs ?? placedAs }

    var body: some View {
        let times = TimeWords(now: moment.date, here: .current)
        Group {
            if let photo = moment.plan.theirs {
                if family == .systemMedium, let mine = moment.plan.mine {
                    HStack(spacing: 0) {
                        picture(mine, words: String(localized: "You"), detail: times.stamp(mine.sentAt, zone: mine.zone))
                        picture(photo, words: moment.partner, detail: times.stamp(photo.sentAt, zone: photo.zone), isRight: true)
                    }
                    .keepsSides()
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
                if let image = UIImage(contentsOfFile: moment.store.smallFile(photo.id).path(percentEncoded: false)) {
                    Image(uiImage: image).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFill()
                }
            }
            .overlay {
                GeometryReader { space in
                    // Keeps the words clear of the photo's frame.
                    let room = FrameView(photo.frame) == nil ? 0 : FrameView.room(in: space.size)
                    VStack(alignment: isRight ? .trailing : .leading, spacing: 1) {
                        if !words.isEmpty { Text(words).font(.sans(size, .callout)).lineLimit(2).readsNormally() }
                        Text(detail).font(.sans(max(size * 0.7, 12), .caption, bold: false)).lineLimit(1).readsNormally()
                    }
                    .multilineTextAlignment(isRight ? .trailing : .leading)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14 + room)
                    .padding(.bottom, 12 + room)
                    .padding(.top, 26)
                    .frame(maxWidth: .infinity, alignment: isRight ? .trailing : .leading)
                    .background { Image(uiImage: .shade).resizable().widgetAccentedRenderingMode(.fullColor) }
                    .frame(maxHeight: .infinity, alignment: .bottom)
                }
            }
            // Painted, so it would turn white in the Clear and Tinted looks.
            .overlay { if look == .fullColor { FrameView(photo.frame) } }
            .clipped()
            .accessibilityElement(children: .combine)
            .accessibilityLabel(photo.fromMe ? "Your photo. \(photo.words) \(detail)" : "Photo from \(photo.name). \(photo.words) \(detail)")
    }

    private var empty: some View {
        FaceToFace(left: SkyHalf(face: .man, isDay: true), right: SkyHalf(face: .woman, isDay: false, isMissing: !moment.isTogether), fill: 0.8, hasSky: look == .fullColor)
            .overlay(alignment: .top) {
                Text(moment.isTogether ? "Waiting for a photo" : "Tap to start").font(.sans(14, .callout)).foregroundStyle(.white).padding(.top, 14)
            }
            .accessibilityElement()
            .accessibilityLabel(moment.isTogether ? "Waiting for a photo" : "Tap to start")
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
                Text(moment.date, style: .time).environment(\.timeZone, zone == .current ? zone : .current).font(.sans(15, .callout, bold: false))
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

extension UIImage {
    /// The same shade the app draws behind words on a photo.
    static let shade = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 128)).image { context in
        let ink = UIColor(Color.ink)
        let colors = [ink.withAlphaComponent(0).cgColor, ink.withAlphaComponent(0.85).cgColor] as CFArray
        guard let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors, locations: nil) else { return }
        context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: 128), options: [])
    }
}
