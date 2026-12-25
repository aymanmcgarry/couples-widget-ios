import SwiftUI

/// Draws a photo frame over whatever it is laid on.
struct FrameView: View {
    private var draw: (FrameBrush) -> Void

    /// The frame a photo was sent with. Nothing for none, or for one this version doesn't know.
    init?(_ name: String?) {
        switch name {
        case "firstLight": draw = { $0.firstLight() }
        default: return nil
        }
    }

    /// How far words have to stay from the edge of a photo this big, to be clear of the frame and its round corners.
    static func room(in photo: CGSize) -> CGFloat { min(photo.width, photo.height) * 0.08 }

    var body: some View {
        Canvas { context, size in draw(FrameBrush(context: context, size: size)) }
            .keepsSides()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The tools the frames in Shared/Frames are drawn with.
struct FrameBrush {
    var context: GraphicsContext
    var size: CGSize

    private var short: CGFloat { min(size.width, size.height) }
    var width: CGFloat { short * 0.05 }
    var radius: CGFloat { short * 0.08 }
    var all: CGRect { CGRect(origin: .zero, size: size) }
    var hole: CGRect { all.insetBy(dx: width, dy: width) }

    /// Colors the ring around the photo.
    func fill(_ colors: [UInt32]) {
        var ring = Path(all)
        ring.addRoundedRect(in: hole, cornerSize: CGSize(width: radius, height: radius))
        context.fill(ring, with: .linearGradient(Gradient(colors: colors.map { Color(hex: $0) }), startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)), style: FillStyle(eoFill: true))
    }

    func dot(at spot: CGPoint, _ width: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: spot.x - width / 2, y: spot.y - width / 2, width: width, height: width))
    }

    /// Evenly spaced points around a rectangle.
    func spots(along box: CGRect, every step: CGFloat) -> [CGPoint] {
        guard step > 0, box.width > 0, box.height > 0 else { return [] }
        let across = max(Int(box.width / step), 1), down = max(Int(box.height / step), 1)
        let x = (0...across).map { box.minX + box.width * CGFloat($0) / CGFloat(across) }
        let y = (1..<max(down, 1)).map { box.minY + box.height * CGFloat($0) / CGFloat(down) }
        return x.map { CGPoint(x: $0, y: box.minY) } + y.map { CGPoint(x: box.maxX, y: $0) }
            + x.reversed().map { CGPoint(x: $0, y: box.maxY) } + y.reversed().map { CGPoint(x: box.minX, y: $0) }
    }
}
