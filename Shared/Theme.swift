import SwiftUI
import WidgetKit

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    static let ink = Color(hex: 0x1B0B5E)
    static let inkSoft = Color(hex: 0x53478A)
    static let sky = Color(hex: 0x1D7BFF)
    static let sun = Color(hex: 0xFFC91F)
    static let moon = Color(hex: 0xFFF6E9)
    static let stop = Color(hex: 0xD61F48)
    static let line = Color(hex: 0xE6E1F5)
    static let mist = Color(hex: 0xF1EEFB)
}

extension LinearGradient {
    static let day = LinearGradient(stops: [.init(color: Color(hex: 0x1D7BFF), location: 0), .init(color: Color(hex: 0x7FD0FF), location: 0.62), .init(color: Color(hex: 0xFFE3A0), location: 1)], startPoint: .top, endPoint: .bottom)
    static let night = LinearGradient(stops: [.init(color: Color(hex: 0x1B0B5E), location: 0), .init(color: Color(hex: 0x8A1FA8), location: 0.6), .init(color: Color(hex: 0xFF5C7A), location: 1)], startPoint: .top, endPoint: .bottom)
    /// Behind words on a photo, so they stay readable on any picture.
    static let shade = LinearGradient(colors: [.clear, Color(hex: 0x1B0B5E).opacity(0.85)], startPoint: .top, endPoint: .bottom)
}

/// The language the app is showing, which can differ from the direction of a view that was turned on purpose.
enum Writing {
    static let isArabic = Bundle.main.preferredLocalizations.first?.hasPrefix("ar") == true
    static let direction: LayoutDirection = isArabic ? .rightToLeft : .leftToRight
}

extension View {
    /// Keeps left and right where they are in every language: faces look at each other, photos and drawings don't flip.
    func keepsSides() -> some View { environment(\.layoutDirection, .leftToRight) }

    /// For words inside something that keeps its sides.
    func readsNormally() -> some View { environment(\.layoutDirection, Writing.direction) }
}

extension Font {
    /// Instrument Sans, growing with the person's text size. It has no Arabic letters, so Arabic has a font of its own.
    static func sans(_ size: CGFloat, _ style: Font.TextStyle = .body, bold: Bool = true) -> Font {
        let name = if Writing.isArabic { bold ? "IBMPlexSansArabic-SemiBold" : "IBMPlexSansArabic-Medium" } else { bold ? "InstrumentSans-SemiBold" : "InstrumentSans-Medium" }
        return .custom(name, size: size, relativeTo: style)
    }
}

/// One half of the split sky: that person's face, in that person's time of day.
struct SkyHalf: Equatable {
    var face: Faces.Face
    var isDay: Bool
    /// Not here yet: shown as a pale outline.
    var isMissing = false

    func missing(_ isGone: Bool) -> SkyHalf {
        var copy = self
        copy.isMissing = isGone
        return copy
    }
}

/// The two people face to face, under a disc that is half sun, half moon.
struct FaceToFace: View {
    var left: SkyHalf
    var right: SkyHalf
    /// How much of the height the faces fill, measured from the bottom.
    var fill: CGFloat = 0.72
    /// Off in a widget that iOS paints in one color, where a sky would become a white block.
    var hasSky = true

    var body: some View {
        GeometryReader { space in
            let half = space.size.width / 2
            let height = min(space.size.height * fill, half * 1.4)
            let disc = height * 0.8
            ZStack(alignment: .bottom) {
                if hasSky {
                    HStack(spacing: 0) {
                        left.isDay ? LinearGradient.day : .night
                        right.isDay ? LinearGradient.day : .night
                    }
                    HStack(spacing: 0) {
                        left.isDay ? Color.sun : .moon
                        right.isDay ? Color.sun : .moon
                    }
                    .frame(width: disc, height: disc)
                    .clipShape(Circle())
                    .padding(.bottom, height - disc - 4)
                }
                HStack(spacing: 8) {
                    face(left, facingRight: true, height: height, width: half - 4, alignment: .bottomTrailing)
                    face(right, facingRight: false, height: height, width: half - 4, alignment: .bottomLeading)
                }
            }
            .frame(width: space.size.width, height: space.size.height, alignment: .bottom)
            .clipped()
        }
        .keepsSides()
        .accessibilityHidden(true)
    }

    private func face(_ half: SkyHalf, facingRight: Bool, height: CGFloat, width: CGFloat, alignment: Alignment) -> some View {
        let image = Image(half.face == .man ? "Man" : "Woman")
        return image
            .renderingMode(half.isMissing ? .template : .original)
            .resizable()
            .widgetAccentedRenderingMode(half.isMissing ? nil : .fullColor)
            .scaledToFit()
            .foregroundStyle(.white.opacity(0.25))
            .scaleEffect(x: (half.face == .man) == facingRight ? 1 : -1)
            .frame(height: height)
            .frame(width: max(width, 0), height: height, alignment: alignment)
            .clipped()
    }
}
