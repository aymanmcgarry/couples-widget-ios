import SwiftUI

/// Draws a photo frame over whatever it is laid on.
struct FrameView: View {
    var frame: PhotoFrame

    /// The frame a photo was sent with. Nothing for none, or for one this version doesn't know.
    init?(_ name: String?) {
        guard let frame = name.flatMap(PhotoFrame.init(rawValue:)) else { return nil }
        self.frame = frame
    }

    init(frame: PhotoFrame) { self.frame = frame }

    var body: some View {
        Canvas { context, size in
            let short = min(size.width, size.height), width = short * 0.05
            let all = CGRect(origin: .zero, size: size)
            let hole = all.insetBy(dx: width, dy: width)
            let radius = short * 0.08
            var ring = Path(all)
            ring.addRoundedRect(in: hole, cornerSize: CGSize(width: radius, height: radius))
            func fill(_ colors: [UInt32]) {
                context.fill(ring, with: .linearGradient(Gradient(colors: colors.map { Color(hex: $0) }), startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)), style: FillStyle(eoFill: true))
            }
            switch frame {
            case .firstLight:
                fill([0x1D7BFF, 0x7FD0FF, 0xFFE3A0, 0xFFC91F])
            case .velvet:
                fill([0xD61F48, 0x8E0F3A])
                let line = Path(roundedRect: hole.insetBy(dx: width * 0.45, dy: width * 0.45), cornerRadius: radius * 0.8)
                context.stroke(line, with: .color(Color(hex: 0xFFB3C7)), lineWidth: max(width * 0.16, 1))
            case .confetti:
                fill([0xFFFFFF, 0xFFFFFF])
                let colors: [UInt32] = [0x1D7BFF, 0xFFC91F, 0xFF5C7A, 0x8A1FA8, 0x12B886]
                for (index, spot) in spots(along: all.insetBy(dx: width / 2, dy: width / 2), every: width * 1.35).enumerated() {
                    context.fill(dot(at: spot, width * 0.6), with: .color(Color(hex: colors[index % colors.count])))
                }
            case .stamp:
                fill([0xFFF6E9, 0xFFF6E9])
                for spot in spots(along: hole, every: width * 1.3) { context.fill(dot(at: spot, width * 0.8), with: .color(Color(hex: 0xFFF6E9))) }
            case .film:
                fill([0x1B0B5E, 0x12073F])
                let step = width * 1.6, count = Int(size.width / step)
                let start = (size.width - CGFloat(count - 1) * step) / 2
                for index in 0..<max(count, 0) {
                    for y in [width / 2, size.height - width / 2] {
                        let notch = CGRect(x: start + CGFloat(index) * step - width * 0.4, y: y - width * 0.25, width: width * 0.8, height: width * 0.5)
                        context.fill(Path(roundedRect: notch, cornerRadius: width * 0.14), with: .color(Color(hex: 0xFFF6E9)))
                    }
                }
            case .goldenHour:
                fill([0xFFB21F, 0xFF5C7A, 0x8A1FA8])
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func dot(at spot: CGPoint, _ width: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: spot.x - width / 2, y: spot.y - width / 2, width: width, height: width))
    }

    /// Evenly spaced points around a rectangle.
    private func spots(along box: CGRect, every step: CGFloat) -> [CGPoint] {
        guard step > 0, box.width > 0, box.height > 0 else { return [] }
        let across = max(Int(box.width / step), 1), down = max(Int(box.height / step), 1)
        let x = (0...across).map { box.minX + box.width * CGFloat($0) / CGFloat(across) }
        let y = (1..<max(down, 1)).map { box.minY + box.height * CGFloat($0) / CGFloat(down) }
        return x.map { CGPoint(x: $0, y: box.minY) } + y.map { CGPoint(x: box.maxX, y: $0) }
            + x.reversed().map { CGPoint(x: $0, y: box.maxY) } + y.reversed().map { CGPoint(x: box.minX, y: $0) }
    }
}
