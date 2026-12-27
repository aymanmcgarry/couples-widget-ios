import SwiftUI
import WidgetKit
import XCTest
@testable import Sill

/// iOS paints a widget white in the Clear and Tinted Home Screen looks, so a painted background becomes a blank block.
@MainActor
final class WidgetLookTests: XCTestCase {
    private func corners(_ look: WidgetRenderingMode, isTogether: Bool) throws -> [CGFloat] {
        let moment = Moment(date: .now, plan: WidgetMoment(date: .now, theirs: nil, mine: nil, hasPlus: false), partner: "Maya", partnerZone: nil, isTogether: isTogether)
        let renderer = ImageRenderer(content: PhotoWidgetView(moment: moment).environment(\.widgetRenderingMode, look).frame(width: 160, height: 160))
        let image = try XCTUnwrap(renderer.cgImage)
        let context = try XCTUnwrap(CGContext(data: nil, width: 160, height: 160, bitsPerComponent: 8, bytesPerRow: 640, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: 160, height: 160))
        let bytes = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        return [2 * 640 + 2 * 4, 2 * 640 + 157 * 4].map { CGFloat(bytes[$0 + 3]) / 255 }
    }

    func testTheSkyIsLeftOutWhenIOSPaintsTheWidgetWhite() throws {
        for isTogether in [true, false] {
            XCTAssertEqual(try corners(.accented, isTogether: isTogether), [0, 0])
            XCTAssertEqual(try corners(.fullColor, isTogether: isTogether), [1, 1])
        }
    }

    /// A picture of every size, in the language of the test. scripts/check.sh draws them in Arabic too.
    func testEverySizeIsDrawn() throws {
        let zone = "Europe/Madrid", now = Date.now, language = Bundle.main.preferredLocalizations.first ?? "en"
        func photo(_ id: String, _ picture: String, fromMe: Bool, hours: Double) throws -> Photo {
            let data = try XCTUnwrap(DemoCloud.picture(picture))
            try XCTUnwrap(Pictures.shrink(data, to: Pictures.smallSize)).write(to: Store.shared.smallFile(id))
            return Photo(id: id, space: "s", fromMe: fromMe, name: fromMe ? "Leo" : "Maya", words: language == "ar" ? "مشتاق لك" : "miss you", sentAt: now.addingTimeInterval(-hours * 3600), zone: fromMe ? TimeZone.current.identifier : zone)
        }
        let theirs = try photo("look-theirs", "harbor", fromMe: false, hours: 1), mine = try photo("look-mine", "pup", fromMe: true, hours: 2)
        defer { for id in ["look-theirs", "look-mine"] { try? FileManager.default.removeItem(at: Store.shared.smallFile(id)) } }
        func moment(_ photo: Photo?, plus: Bool, together: Bool = true) -> Moment {
            Moment(date: now, plan: WidgetMoment(date: now, theirs: photo, mine: plus ? mine : nil, hasPlus: plus), partner: "Maya", partnerZone: zone, isTogether: together)
        }
        func keep(_ name: String, _ width: CGFloat, _ height: CGFloat, _ view: some View) throws {
            let renderer = ImageRenderer(content: view.frame(width: width, height: height).environment(\.layoutDirection, language == "ar" ? .rightToLeft : .leftToRight))
            renderer.scale = 3
            let picture = XCTAttachment(image: try XCTUnwrap(renderer.uiImage))
            picture.name = "W \(language) \(name)"
            picture.lifetime = .keepAlways
            add(picture)
        }
        try keep("small", 170, 170, PhotoWidgetView(moment: moment(theirs, plus: false), drawnAs: .systemSmall))
        try keep("medium, both", 364, 170, PhotoWidgetView(moment: moment(theirs, plus: true), drawnAs: .systemMedium))
        try keep("large", 364, 382, PhotoWidgetView(moment: moment(theirs, plus: true), drawnAs: .systemLarge))
        var framed = theirs
        framed.frame = Monthly.sets[0].frame
        try keep("small, framed", 170, 170, PhotoWidgetView(moment: moment(framed, plus: false), drawnAs: .systemSmall))
        try keep("large, framed", 364, 382, PhotoWidgetView(moment: moment(framed, plus: true), drawnAs: .systemLarge))
        try keep("small, waiting", 170, 170, PhotoWidgetView(moment: moment(nil, plus: false), drawnAs: .systemSmall))
        try keep("small, not started", 170, 170, PhotoWidgetView(moment: moment(nil, plus: false, together: false), drawnAs: .systemSmall))
        try keep("lock screen, words", 172, 76, WordsWidgetView(moment: moment(theirs, plus: true)).background(Color.ink).foregroundStyle(.white))
        try keep("lock screen, clock", 172, 76, WordsWidgetView(moment: moment(theirs, plus: false)).background(Color.ink).foregroundStyle(.white))
    }

    /// What the widgets say is tested in Core. These make sure the drawing really uses it.
    func testPlusAndTheOtherClockAreDrawn() throws {
        let now = Date(timeIntervalSince1970: 1_798_126_860)
        func photo(_ id: String, fromMe: Bool) -> Photo { Photo(id: id, space: "s", fromMe: fromMe, name: "", words: "miss you", sentAt: now, zone: "Europe/Madrid") }
        func draw(_ view: some View) throws -> Data {
            try XCTUnwrap(ImageRenderer(content: view.frame(width: 364, height: 170).background(Color.ink).foregroundStyle(.white)).uiImage?.pngData())
        }
        func moment(mine: Bool = true, plus: Bool, zone: String = "Europe/Madrid") -> Moment {
            Moment(date: now, plan: WidgetMoment(date: now, theirs: photo("t", fromMe: false), mine: mine ? photo("m", fromMe: true) : nil, hasPlus: plus), partner: "Maya", partnerZone: zone, isTogether: true)
        }
        let alone = try draw(PhotoWidgetView(moment: moment(mine: false, plus: false), drawnAs: .systemMedium))
        XCTAssertEqual(try draw(PhotoWidgetView(moment: moment(plus: false), drawnAs: .systemMedium)), alone, "side by side is part of Plus")
        XCTAssertNotEqual(try draw(PhotoWidgetView(moment: moment(plus: true), drawnAs: .systemMedium)), alone)
        XCTAssertNotEqual(try draw(WordsWidgetView(moment: moment(plus: false))), try draw(WordsWidgetView(moment: moment(plus: false, zone: "Asia/Tokyo"))), "the partner's clock, not ours")
        XCTAssertNotEqual(try draw(WordsWidgetView(moment: moment(plus: false))), try draw(WordsWidgetView(moment: moment(plus: true))))
    }

    /// Apple sends the notification with the words this phone gave it, so they must be in the app's language.
    func testTheNotificationSpeaksTheAppsLanguage() {
        let isArabic = Bundle.main.preferredLocalizations.first == "ar"
        XCTAssertEqual(LiveCloud.alert.alertBody, isArabic ? "شيء جديد من شريكك" : "Something new from your person")
    }
}
