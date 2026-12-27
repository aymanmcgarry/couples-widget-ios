import ImageIO
import UIKit
import XCTest
@testable import Sill

final class PictureTests: XCTestCase {
    private func jpeg(_ size: CGSize, location: Bool = false, sideways: Bool = false) throws -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.orange.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        let output = NSMutableData()
        let target = try XCTUnwrap(CGImageDestinationCreateWithData(output, "public.jpeg" as CFString, 1, nil))
        var details: [CFString: Any] = [:]
        if location { details[kCGImagePropertyGPSDictionary] = [kCGImagePropertyGPSLatitude: 41.88, kCGImagePropertyGPSLongitude: 87.63] }
        if sideways { details[kCGImagePropertyOrientation] = 6 }
        CGImageDestinationAddImage(target, try XCTUnwrap(image.cgImage), details as CFDictionary)
        CGImageDestinationFinalize(target)
        return output as Data
    }

    private func details(_ data: Data) throws -> [CFString: Any] {
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        return CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
    }

    func testEveryFrameIsDrawn() {
        for set in Monthly.sets { XCTAssertNotNil(FrameView(set.frame), set.title) }
        XCTAssertNil(FrameView("fromANewerVersion"))
        XCTAssertNil(FrameView(nil))
    }

    /// Settings promises this: location and camera details never leave the phone.
    func testLocationIsRemoved() throws {
        let original = try jpeg(CGSize(width: 3000, height: 2000), location: true)
        XCTAssertNotNil(try details(original)[kCGImagePropertyGPSDictionary])
        let sent = try XCTUnwrap(Pictures.shrink(original, to: Pictures.sentSize))
        XCTAssertNil(try details(sent)[kCGImagePropertyGPSDictionary])
        XCTAssertEqual(try details(sent)[kCGImagePropertyPixelWidth] as? Int, Pictures.sentSize)
    }

    func testSidewaysPhotosEndUpUpright() throws {
        let sent = try XCTUnwrap(Pictures.shrink(try jpeg(CGSize(width: 800, height: 600), sideways: true), to: Pictures.sentSize))
        XCTAssertEqual(try details(sent)[kCGImagePropertyPixelWidth] as? Int, 600)
        XCTAssertEqual(try details(sent)[kCGImagePropertyPixelHeight] as? Int, 800)
    }

    /// The line has to land where the finger was, also when the picture's edges are cut off on screen.
    @MainActor func testDrawingEndsUpInThePicture() throws {
        let place = FilledPicture(picture: CGSize(width: 1600, height: 1200), box: CGSize(width: 300, height: 360))
        XCTAssertEqual(place.onPicture(CGPoint(x: 150, y: 180)).x, 800, accuracy: 0.01)
        XCTAssertEqual(place.onPicture(CGPoint(x: 150, y: 180)).y, 600, accuracy: 0.01)
        XCTAssertEqual(place.onPicture(.zero).x, 300, accuracy: 0.01)
        XCTAssertEqual(place.onPicture(.zero).y, 0, accuracy: 0.01)

        let plain = try XCTUnwrap(UIImage(data: try jpeg(CGSize(width: 400, height: 300))))
        let drawn = Doodle.draw([Stroke(color: .sky, points: [CGPoint(x: 100, y: 150), CGPoint(x: 300, y: 150)]), Stroke(color: .white, points: [CGPoint(x: 50, y: 50)])], on: plain)
        XCTAssertEqual(drawn.size, plain.size)
        XCTAssertGreaterThan(try color(drawn, 200, 150).blue, 0.8)
        XCTAssertGreaterThan(try color(drawn, 50, 50).blue, 0.8, "a tap makes a dot")
        XCTAssertLessThan(try color(drawn, 200, 250).blue, 0.2, "the rest of the photo stays as it was")
        XCTAssertTrue(Doodle.draw([], on: plain) === plain)
    }

    private func color(_ image: UIImage, _ x: Int, _ y: Int) throws -> (red: Double, blue: Double) {
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = try XCTUnwrap(CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let cut = try XCTUnwrap(image.cgImage?.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)))
        context.draw(cut, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return (Double(pixel[0]) / 255, Double(pixel[2]) / 255)
    }

    @MainActor func testWordsWithoutAPhotoAreAPictureLikeAnyOther() throws {
        let day = try XCTUnwrap(WordsCard.picture(isDay: true)), night = try XCTUnwrap(WordsCard.picture(isDay: false))
        XCTAssertNotEqual(day, night)
        let sent = try XCTUnwrap(Pictures.shrink(day, to: Pictures.sentSize))
        XCTAssertEqual(try details(sent)[kCGImagePropertyPixelWidth] as? Int, 1200)
        XCTAssertEqual(try details(sent)[kCGImagePropertyPixelHeight] as? Int, 1440)
    }

    /// The example must show a same-hour pair wherever and whenever it is opened, and never a photo from the future.
    func testTheExampleAlwaysHasAPair() throws {
        for zone in ["America/Chicago", "Europe/Copenhagen", "Asia/Tokyo", "Pacific/Auckland", "Pacific/Honolulu", "Asia/Kolkata"] {
            for hour in 0..<48 {
                let now = Date(timeIntervalSince1970: 1_798_126_860 + Double(hour) * 3600)
                let (theirs, mine) = ExampleCloud.morning(before: now, here: zone)
                XCTAssertLessThanOrEqual(max(theirs, mine), now, zone)
                let couple = Couple(space: "s", spaceOwner: "o", side: .host, stage: .together, me: Person(name: "A", zone: zone), partner: Person(name: "B", zone: ExampleCloud.there))
                let photos = [Photo(id: "a", space: "s", fromMe: true, name: "A", words: "", sentAt: mine, zone: zone), Photo(id: "b", space: "s", fromMe: false, name: "B", words: "", sentAt: theirs, zone: ExampleCloud.there)]
                XCTAssertEqual(AppState(couple: couple, photos: photos).hourPairs(at: now).first?.hour, 8, "\(zone) \(hour)")
            }
        }
    }

    func testTheExampleAnswersAndKeepsToItself() async throws {
        let example = ExampleCloud()
        let state = example.store.read()
        XCTAssertEqual(state.photos.count, 3, "its pictures are in the app")
        XCTAssertNotEqual(example.store.folder, Store.shared.folder)
        let couple = try XCTUnwrap(state.couple)
        let before = try await example.changes(in: couple, since: nil)
        XCTAssertTrue(before.photos.isEmpty)
        try await example.send(state.photos[0], file: example.store.photoFile("example-cakes"), in: couple)
        let after = try await example.changes(in: couple, since: nil)
        XCTAssertEqual(after.photos.map(\.side), [.guest])
        XCTAssertEqual(after.hearts.map(\.photo), [state.photos[0].id], "and a heart comes with the answer")
        let again = try await example.changes(in: couple, since: nil)
        XCTAssertTrue(again.photos.isEmpty)
    }

    /// Widgets show the example only while it is open, never next to a real couple, and not for longer than an hour.
    func testWidgetsShowTheExampleOnlyWhileItIsOpen() throws {
        let real = Store.shared.folder, before = Store.shared.read()
        defer { _ = try? Store.shared.update { $0 = before } }
        try Store.shared.update { $0.couple = nil }
        Store.deleteExample()
        XCTAssertEqual(Store.forWidgets().folder, real)
        let example = ExampleCloud()
        XCTAssertEqual(Store.forWidgets().folder, example.store.folder)
        XCTAssertNotNil(Store.forWidgets().read().widgetPlan(from: .now).first?.theirs)
        XCTAssertEqual(Store.forWidgets(now: .now.addingTimeInterval(3700)).folder, real)
        try Store.shared.update { $0.couple = example.store.read().couple }
        XCTAssertEqual(Store.forWidgets().folder, real, "real photos always win")
        try Store.shared.update { $0.couple = nil }
        Store.deleteExample()
        XCTAssertEqual(Store.forWidgets().folder, real)
    }

    func testOddFiles() throws {
        XCTAssertNil(Pictures.shrink(Data("not a photo".utf8), to: 100))
        XCTAssertNotNil(Pictures.shrink(try jpeg(CGSize(width: 1, height: 1)), to: 100))
        XCTAssertNotNil(Pictures.shrink(try jpeg(CGSize(width: 9000, height: 40)), to: 1600))
    }
}
