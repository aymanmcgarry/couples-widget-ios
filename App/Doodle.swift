import SwiftUI

/// A line drawn with a finger, measured in the picture's own points, so it lands on the same spot at any size.
struct Stroke: Equatable {
    var color: Color
    var points: [CGPoint]
}

/// Where a picture sits when it fills a box and its edges are cut off.
struct FilledPicture {
    var picture: CGSize
    var box: CGSize

    var scale: CGFloat { max(box.width / max(picture.width, 1), box.height / max(picture.height, 1)) }
    var corner: CGPoint { CGPoint(x: (box.width - picture.width * scale) / 2, y: (box.height - picture.height * scale) / 2) }

    func onPicture(_ point: CGPoint) -> CGPoint {
        CGPoint(x: (point.x - corner.x) / scale, y: (point.y - corner.y) / scale)
    }
}

enum Doodle {
    static let colors: [Color] = [.white, .sun, .stop, .sky]

    /// Thick enough to read on a small widget.
    static func width(on picture: CGSize) -> CGFloat { min(picture.width, picture.height) * 0.018 }

    static func path(_ points: [CGPoint]) -> Path {
        Path { path in
            guard let first = points.first else { return }
            path.move(to: first)
            // A single tap makes a dot.
            if points.count == 1 { path.addLine(to: first) }
            for (one, two) in zip(points, points.dropFirst()) {
                path.addQuadCurve(to: CGPoint(x: (one.x + two.x) / 2, y: (one.y + two.y) / 2), control: one)
            }
            if let last = points.last { path.addLine(to: last) }
        }
    }

    /// The picture with the lines on it. What is sent is this one picture, so the partner's phone needs nothing new.
    static func draw(_ strokes: [Stroke], on image: UIImage) -> UIImage {
        guard !strokes.isEmpty else { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        format.opaque = true
        return UIGraphicsImageRenderer(size: image.size, format: format).image { context in
            image.draw(at: .zero)
            context.cgContext.setLineCap(.round)
            context.cgContext.setLineJoin(.round)
            context.cgContext.setLineWidth(width(on: image.size))
            for stroke in strokes {
                context.cgContext.setStrokeColor(UIColor(stroke.color).cgColor)
                context.cgContext.addPath(path(stroke.points).cgPath)
                context.cgContext.strokePath()
            }
        }
    }
}

/// The lines on top of the picture, and the finger that draws them.
struct DoodleLayer: View {
    var picture: CGSize
    var color: Color
    var isDrawing: Bool
    @Binding var strokes: [Stroke]
    var finished: () -> Void
    @State private var isDown = false

    var body: some View {
        GeometryReader { space in
            let place = FilledPicture(picture: picture, box: space.size)
            Canvas { context, _ in
                context.translateBy(x: place.corner.x, y: place.corner.y)
                context.scaleBy(x: place.scale, y: place.scale)
                for stroke in strokes {
                    context.stroke(Doodle.path(stroke.points), with: .color(stroke.color),
                                   style: StrokeStyle(lineWidth: Doodle.width(on: picture), lineCap: .round, lineJoin: .round))
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    let point = place.onPicture(drag.location)
                    if isDown, !strokes.isEmpty { strokes[strokes.count - 1].points.append(point) } else {
                        isDown = true
                        strokes.append(Stroke(color: color, points: [point]))
                    }
                }
                .onEnded { _ in isDown = false; finished() }, isEnabled: isDrawing)
        }
        .keepsSides()
        .allowsHitTesting(isDrawing)
        .accessibilityElement()
        .accessibilityLabel("Drawing area")
        .accessibilityHidden(!isDrawing)
        .accessibilityAddTraits(.allowsDirectInteraction)
    }
}

/// Colors, undo and done, in place of the words while drawing.
struct DoodleBar: View {
    @Binding var color: Color
    @Binding var strokes: [Stroke]
    var changed: () -> Void
    var done: () -> Void
    private let names: [LocalizedStringResource] = ["White", "Yellow", "Red", "Blue"]

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                ForEach(Array(Doodle.colors.enumerated()), id: \.offset) { index, choice in
                    Button { color = choice } label: {
                        Circle().fill(choice).overlay { Circle().strokeBorder(Color.ink.opacity(0.35), lineWidth: 1) }
                            .padding(5)
                            .overlay { if color == choice { Circle().strokeBorder(Color.ink, lineWidth: 3) } }
                            .frame(width: 46, height: 46)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(names[index]))
                    .accessibilityAddTraits(color == choice ? .isSelected : [])
                }
                Spacer()
                Button { _ = strokes.popLast(); changed() } label: { Image(systemName: "arrow.uturn.backward") }
                    .buttonStyle(RoundButton())
                    .disabled(strokes.isEmpty)
                    .opacity(strokes.isEmpty ? 0.4 : 1)
                    .accessibilityLabel("Undo")
            }
            Button("Done", action: done).buttonStyle(BigButton())
        }
    }
}

/// Something to write on when there is nothing to photograph: the sky over the sender right now.
struct WordsCard: View {
    var isDay: Bool

    var body: some View {
        ZStack {
            isDay ? LinearGradient.day : .night
            Circle().fill(isDay ? Color.sun : .moon).frame(width: 460, height: 460).offset(y: -170)
        }
        .frame(width: 1200, height: 1440)
    }

    @MainActor static func picture(isDay: Bool) -> Data? {
        ImageRenderer(content: WordsCard(isDay: isDay)).uiImage?.jpegData(compressionQuality: 0.9)
    }
}
