import XCTest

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
        self is WalkthroughTests && !(self is ArabicTests) && app.frame.size == CGSize(width: 402, height: 874)
            && ProcessInfo.processInfo.operatingSystemVersion.majorVersion == 26
    }

    func compare(_ picture: String) {
        guard isComparable, let screen = try? app.snapshot() else { return }
        var found: [String] = []
        func collect(_ element: any XCUIElementSnapshot) {
            // What Apple draws and changes by itself.
            if [.keyboard, .statusBar, .datePicker].contains(element.elementType) || element.identifier == "ActivityListView" || element.label.contains(" scroll bar, ") || element.label == "Typing Predictions" { return }
            let state = (element.isEnabled ? "" : " off") + (element.isSelected ? " chosen" : "")
            let words = Self.withoutTimes(element.label), value = Self.withoutTimes(element.value as? String ?? "")
            if !(words + value).isEmpty, element.elementType != .image, screen.frame.contains(element.frame) {
                found.append([String(element.elementType.rawValue) + state, words, value, String(Int(element.frame.height.rounded()))].joined(separator: " | "))
            }
            element.children.forEach(collect)
        }
        collect(screen)
        // The keyboard's own tip, which comes once on a new phone.
        if found.contains(where: { $0.contains("Speed up your typing") }) { found.removeAll { $0.contains("Speed up your typing") || $0.contains(" | Continue | ") } }
        seenScreens[picture] = found.sorted()
        guard let wanted = Self.expected[picture] else { return }
        problems += Self.differences(found, wanted).map { "\(picture): \($0)" }
    }

    /// Clocks and dates change from run to run.
    private static func withoutTimes(_ text: String) -> String {
        text.replacing("\u{202F}", with: " ")
            .replacing(#/((Mon|Tue|Wed|Thu|Fri|Sat|Sun) )?\d{1,2}:\d{2} (AM|PM)/#, with: "TIME")
            .replacing(#/(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec) \d{1,2}(, \d{4})?/#, with: "DATE")
            .replacing(#/\d+ (hours?|minutes?) apart/#, with: "TIME apart")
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
