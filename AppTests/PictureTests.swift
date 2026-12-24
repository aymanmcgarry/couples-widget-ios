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

    func testOddFiles() throws {
        XCTAssertNil(Pictures.shrink(Data("not a photo".utf8), to: 100))
        XCTAssertNotNil(Pictures.shrink(try jpeg(CGSize(width: 1, height: 1)), to: 100))
        XCTAssertNotNil(Pictures.shrink(try jpeg(CGSize(width: 9000, height: 40)), to: 1600))
    }
}
