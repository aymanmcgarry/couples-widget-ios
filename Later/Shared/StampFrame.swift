import SwiftUI

extension FrameBrush {
    func stamp() {
        fill([0xFFF6E9, 0xFFF6E9])
        for spot in spots(along: hole, every: width * 1.3) { context.fill(dot(at: spot, width * 0.8), with: .color(Color(hex: 0xFFF6E9))) }
    }
}
