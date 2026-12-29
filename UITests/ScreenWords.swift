import XCTest

/// A picture of the screen at a sixth of its size, to notice colors, drawings and places. Under the status bar, which shows the real time.
struct SmallPicture {
    static let width = 67, height = 146, top = 10
    private var colors: [UInt8]

    init?(_ image: UIImage) {
        guard let picture = image.cgImage else { return nil }
        colors = Array(repeating: 255, count: Self.width * Self.height * 4)
        let isDrawn = colors.withUnsafeMutableBytes { bytes -> Bool in
            guard let page = Self.page(bytes.baseAddress) else { return false }
            page.interpolationQuality = .high
            page.draw(picture, in: CGRect(x: 0, y: 0, width: Self.width, height: Self.height))
            return true
        }
        if !isDrawn { return nil }
    }

    private static func page(_ bytes: UnsafeMutableRawPointer?) -> CGContext? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGContext(data: bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    }

    var png: Data? {
        var copy = colors
        return copy.withUnsafeMutableBytes { Self.page($0.baseAddress)?.makeImage() }.flatMap { UIImage(cgImage: $0).pngData() }
    }

    /// Nothing if the two look the same. Otherwise how many of the dots differ, and where: more than 5 clearly, or more than 10 a little, which is what another color of a small text does. `end` is where the keyboard starts, which iOS draws light or dark as it likes.
    func change(from before: SmallPicture, end: CGFloat) -> String? {
        var rows: [Int] = [], columns: [Int] = [], clear = 0
        for y in Self.top..<max(Self.top, min(Self.height, Int(end / 6) - 2)) {
            for x in 0..<Self.width {
                let dot = (y * Self.width + x) * 4
                let change = (0..<3).map { abs(Int(colors[dot + $0]) - Int(before.colors[dot + $0])) }.max() ?? 0
                if change > 40 { clear += 1 }
                if change > 25 { rows.append(y); columns.append(x) }
            }
        }
        guard clear > 5 || rows.count > 10, let top = rows.min(), let bottom = rows.max(), let left = columns.min(), let right = columns.max() else { return nil }
        return "\(rows.count) dots, from \(left * 6), \(top * 6) to \(right * 6 + 6), \(bottom * 6 + 6)"
    }
}

/// Every text on every photographed screen, how tall it is, and whether a button is off or chosen, against the list that was looked at last: Screens/iphone-17.json.
/// It notices what a walkthrough walks past: a wrong price, a button that is gone or shouldn't be there, a text cut to two lines.
///
/// After changing a screen on purpose, take the new list from the results ("screens ...json"), read the differences and commit it:
///     python3 scripts/screens.py results
extension ScreenTests {
    private static let expected: [String: [String]] = {
        guard let file = Bundle(for: ScreenTests.self).url(forResource: "iphone-17", withExtension: "json"), let data = try? Data(contentsOf: file) else { return [:] }
        return (try? JSONDecoder().decode([String: [String]].self, from: data)) ?? [:]
    }()

    /// Only in English on an iPhone 17 with iOS 26, the way the list was made.
    private var isComparable: Bool {
        (self is WalkthroughTests || self is DetailTests) && !(self is ArabicTests) && app.frame.size == CGSize(width: 402, height: 874)
            && ProcessInfo.processInfo.operatingSystemVersion.majorVersion == 26
    }

    func compare(_ picture: String, _ shot: XCUIScreenshot) {
        guard isComparable, let screen = try? app.snapshot() else { return }
        var found: [String] = [], end = screen.frame.height + 12
        func collect(_ element: any XCUIElementSnapshot) {
            if element.elementType == .keyboard || element.label == "Typing Predictions", element.frame.height > 0 { end = min(end, element.frame.minY) }
            // What Apple draws and changes by itself.
            if [.keyboard, .statusBar, .datePicker].contains(element.elementType) || element.identifier == "ActivityListView" || element.label.contains(" scroll bar, ") || element.label == "Typing Predictions" { return }
            let state = (element.isEnabled ? "" : " off") + (element.isSelected ? " chosen" : "")
            let words = element.label.replacing("\u{202F}", with: " "), value = (element.value as? String ?? "").replacing("\u{202F}", with: " ")
            if !(words + value).isEmpty, element.elementType != .image, screen.frame.contains(element.frame) {
                found.append([String(element.elementType.rawValue) + state, words, value, String(Int(element.frame.height.rounded()))].joined(separator: " | "))
            }
            element.children.forEach(collect)
        }
        collect(screen)
        // The keyboard's own tip, which comes once on a new phone.
        if found.contains(where: { $0.contains("Speed up your typing") }) { found.removeAll { $0.contains("Speed up your typing") || $0.contains(" | Continue | ") } }
        seenScreens[picture] = found.sorted()
        if let small = SmallPicture(shot.image), let png = small.png {
            let copy = XCTAttachment(data: png, uniformTypeIdentifier: "public.png")
            copy.name = "small " + picture
            copy.lifetime = .keepAlways
            add(copy)
            if let file = Bundle(for: ScreenTests.self).url(forResource: "small " + picture, withExtension: "png"),
               let before = UIImage(contentsOfFile: file.path(percentEncoded: false)).flatMap(SmallPicture.init), let change = small.change(from: before, end: end) {
                problems.append("\(picture) looks different: \(change)")
            }
        }
        guard let wanted = Self.expected[picture] else { return }
        problems += Self.differences(found, wanted).map { "\(picture): \($0)" }
    }

    /// Texts that are gone, new, or 4 points or more taller or shorter than they were.
    static func differences(_ found: [String], _ wanted: [String]) -> [String] {
        func parts(_ line: String) -> (words: String, height: Int) {
            let cut = line.range(of: " | ", options: .backwards)
            return (cut.map { String(line[..<$0.lowerBound]) } ?? line, cut.flatMap { Int(line[$0.upperBound...]) } ?? 0)
        }
        let now = Dictionary(grouping: found.map(parts), by: \.words).mapValues { $0.map(\.height).sorted() }
        let before = Dictionary(grouping: wanted.map(parts), by: \.words).mapValues { $0.map(\.height).sorted() }
        return Set(now.keys).union(before.keys).sorted().compactMap { words in
            let new = now[words] ?? [], old = before[words] ?? []
            if new.count != old.count { return "\(old.count) before, now \(new.count): “\(words)”" }
            return zip(new, old).contains { abs($0 - $1) > 3 } ? "height was \(old), now \(new): “\(words)”" : nil
        }
    }

    func keepSeenScreens() {
        guard !seenScreens.isEmpty, let data = try? JSONEncoder().encode(seenScreens) else { return }
        let list = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        list.name = "screens " + name.filter(\.isLetter)
        list.lifetime = .keepAlways
        add(list)
    }
}
