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

    func testOddFiles() throws {
        XCTAssertNil(Pictures.shrink(Data("not a photo".utf8), to: 100))
        XCTAssertNotNil(Pictures.shrink(try jpeg(CGSize(width: 1, height: 1)), to: 100))
        XCTAssertNotNil(Pictures.shrink(try jpeg(CGSize(width: 9000, height: 40)), to: 1600))
    }
}
