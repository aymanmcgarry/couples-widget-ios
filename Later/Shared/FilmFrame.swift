import SwiftUI

extension FrameBrush {
    func film() {
        fill([0x1B0B5E, 0x12073F])
        let step = width * 1.6, count = Int(size.width / step)
        let start = (size.width - CGFloat(count - 1) * step) / 2
        for index in 0..<max(count, 0) {
            for y in [width / 2, size.height - width / 2] {
                let notch = CGRect(x: start + CGFloat(index) * step - width * 0.4, y: y - width * 0.25, width: width * 0.8, height: width * 0.5)
                context.fill(Path(roundedRect: notch, cornerRadius: width * 0.14), with: .color(Color(hex: 0xFFF6E9)))
            }
        }
    }
}
