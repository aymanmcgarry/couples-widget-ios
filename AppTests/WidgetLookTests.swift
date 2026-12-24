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
}
