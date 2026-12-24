import SwiftUI

extension FrameBrush {
    func confetti() {
        fill([0xFFFFFF, 0xFFFFFF])
        let colors: [UInt32] = [0x1D7BFF, 0xFFC91F, 0xFF5C7A, 0x8A1FA8, 0x12B886]
        for (index, spot) in spots(along: all.insetBy(dx: width / 2, dy: width / 2), every: width * 1.35).enumerated() {
            context.fill(dot(at: spot, width * 0.6), with: .color(Color(hex: colors[index % colors.count])))
        }
    }
}
