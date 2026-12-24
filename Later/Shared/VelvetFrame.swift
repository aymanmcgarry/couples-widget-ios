import SwiftUI

extension FrameBrush {
    func velvet() {
        fill([0xD61F48, 0x8E0F3A])
        let line = Path(roundedRect: hole.insetBy(dx: width * 0.45, dy: width * 0.45), cornerRadius: radius * 0.8)
        context.stroke(line, with: .color(Color(hex: 0xFFB3C7)), lineWidth: max(width * 0.16, 1))
    }
}
