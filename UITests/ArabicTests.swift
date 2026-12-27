import XCTest

/// Every walkthrough again in Arabic, from right to left. Runs only when asked: only = SillUITests/ArabicTests.
/// The English texts in the tests are looked up in the app's own translations, so a missing one fails.
final class ArabicTests: WalkthroughTests {
    private static let locale = Locale(identifier: "ar_SA")
    /// Each English text with its Arabic one, or with all of its plural forms.
    private static let catalog: [(english: String, arabic: [String])] = {
        guard let folder = Bundle(for: ArabicTests.self).url(forResource: "ar", withExtension: "lproj") else { return [] }
        let plain = NSDictionary(contentsOf: folder.appending(path: "Localizable.strings")) as? [String: String] ?? [:]
        let plural = NSDictionary(contentsOf: folder.appending(path: "Localizable.stringsdict")) as? [String: [String: Any]] ?? [:]
        let forms = plural.mapValues { entry in
            entry.values.compactMap { $0 as? [String: String] }.flatMap { $0.filter { !$0.key.hasPrefix("NSString") }.values }
        }
        return plain.map { (blanks($0.key), [$0.value]) } + forms.map { (blanks($0.key), $0.value) }
    }()

    /// Texts that Apple's formatters write, so no translation holds them.
    private static let written = ["7 hours apart": ["بين الصورتين"], "$14.99": ["14.99"], "$1.99": ["1.99"], "You,": ["أنت"], "Sill photos": ["صور", "Sill"]]

    private var region = "ar_SA"

    override func setUp() {
        super.setUp()
        executionTimeAllowance = 600
        XCTAssertGreaterThan(Self.catalog.count, 300, "the Arabic texts aren’t in the test")
    }

    override func start(_ scene: String, _ more: [String] = []) {
        super.start(scene, ["-AppleLanguages", "(ar)", "-AppleLocale", region] + more)
    }

    // MARK: From English to Arabic

    /// "Show Maya your day" becomes "Show %@ your day", the way the translations store it.
    private static func blanks(_ text: String) -> String {
        text.replacing(#/%\d\$/#, with: "%").replacing(#/Maya|Leo/#, with: "%@").replacing(#/\d+/#, with: "%lld")
    }

    private static func filled(_ text: String) -> [String] { text.matches(of: #/Maya|Leo|\d+/#).map { String($0.output) } }

    /// The parts of an Arabic text around its blanks.
    private static func parts(_ arabic: String) -> [String] {
        arabic.split(separator: #/[\u{2068}\u{2069}\n]|%(\d\$)?(@|lld)/#).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    /// 14.99 can also be written ١٤٫٩٩.
    private static func arabicDigits(_ text: String) -> String {
        String(text.map { character in
            if character == "." { return "٫" }
            guard let digit = character.wholeNumberValue, character.isASCII, let scalar = Unicode.Scalar(0x0660 + digit) else { return character }
            return Character(scalar)
        })
    }

    private static func shows(_ text: String) -> NSPredicate { NSPredicate(format: "label CONTAINS[c] %@ OR label CONTAINS %@", text, arabicDigits(text)) }

    private static func arabic(_ text: String, isStart: Bool) -> NSPredicate {
        let wanted = blanks(text), names = filled(text).map(shows)
        let exact = catalog.filter { $0.english == wanted }
        let found = exact.isEmpty ? catalog.filter { entry in
            guard let place = entry.english.range(of: wanted, options: .caseInsensitive) else { return false }
            return !isStart || place.lowerBound == entry.english.startIndex
        } : exact
        var options = written[text].map { [NSCompoundPredicate(andPredicateWithSubpredicates: $0.map(shows))] } ?? []
        for form in found.flatMap(\.arabic) {
            let pieces = parts(form)
            var all = pieces.map { NSPredicate(format: "label CONTAINS %@", $0) } + names
            if isStart, let first = pieces.first, form.hasPrefix(first) { all.append(NSPredicate(format: "label BEGINSWITH %@", first)) }
            options.append(NSCompoundPredicate(andPredicateWithSubpredicates: all))
        }
        // What a person typed stays as it is, and so do times.
        if options.isEmpty { return shows(text) }
        return NSCompoundPredicate(orPredicateWithSubpredicates: options)
    }

    override func has(_ parts: String...) -> NSPredicate { NSCompoundPredicate(andPredicateWithSubpredicates: parts.map { Self.arabic($0, isStart: false) }) }
    override func begins(_ text: String) -> NSPredicate { Self.arabic(text, isStart: true) }

    override func words(_ text: String) -> String {
        let wanted = Self.blanks(text), filled = Self.filled(text)
        guard let entry = Self.catalog.first(where: { $0.english == wanted }), var arabic = entry.arabic.first else { XCTFail("No Arabic for “\(text)”"); return text }
        if entry.arabic.count > 1 {
            // Apple picks the plural form; 30 and 412 both use the one for eleven and up.
            arabic = Bundle(for: Self.self).path(forResource: "ar", ofType: "lproj").flatMap(Bundle.init(path:))?
                .localizedString(forKey: text.replacing(#/\d+/#, with: "%lld"), value: nil, table: nil) ?? arabic
        }
        let values = filled.map { value -> CVarArg in Int(value) ?? value }
        return String(format: arabic, locale: Self.locale, arguments: values)
    }

    // MARK: What every photographed screen must pass

    /// Words that stay in Latin letters, and what the example people typed.
    private static let latin: Set<String> = ["Maya", "Leo", "Sill", "Plus", "iCloud", "Apple", "iPhone", "iPad", "iOS", "App", "Store", "Face", "Touch", "ID", "Instrument", "Sans", "IBM", "Plex", "Arabic", "SIL", "Open", "Font", "License", "Maximiliana", "Rosalind", "US", "USD"]
    private static let typed = ["hi from here", "miss you", "lunch is this way", "look who I met", "wish you were here", "on my way to work", "breakfast here", "on my way home", "can’t wait for Friday", "half written", "2benny", "Noam", "Jemima & Lila", "Petra Bensted", "Hugo A. Quintero G", "Flickr", "CC BY", "WWWWWWWWWW", "WWWWWWWW"]

    override func look(at picture: String) {
        if let screen = try? app.snapshot() {
            var labels: [String] = []
            func collect(_ element: any XCUIElementSnapshot) {
                // Apple's share sheet stays partly English in the simulator.
                if [.keyboard, .statusBar].contains(element.elementType) || element.identifier == "ActivityListView" { return }
                // Drawn symbols carry Apple’s name for them, which VoiceOver never reads here.
                if element.elementType != .image { labels.append(element.label) }
                element.children.forEach(collect)
            }
            collect(screen)
            for label in Set(labels) {
                var rest = label.replacing(#/[\w.]+@[\w.]+/#, with: "")
                for text in Self.typed { rest = rest.replacingOccurrences(of: text, with: "", options: .caseInsensitive) }
                let left = rest.matches(of: #/[A-Za-z]{2,}/#).map { String($0.output) }.filter { !Self.latin.contains($0) }
                if !left.isEmpty { problems.append("\(picture): English in “\(label.prefix(80))”") }
            }
        }
        // Apple's check calls whole Arabic lines cut off (seen in 59 pictures), so it only lists what to look at. It also
        // crashes Apple's own question box from right to left.
        guard !app.alerts.firstMatch.exists else { return }
        try? app.performAccessibilityAudit(for: .textClipped) { issue in
            print("LOOK AT \(picture): cut off? [\(issue.element?.label.prefix(60) ?? "no element")]")
            return true
        }
    }

    // MARK: Only for Arabic

    /// Buttons change sides, people and photos don't.
    func testWhatTurnsAround() {
        start("together")
        see("Show Maya your day")
        let middle = app.frame.midX
        XCTAssertGreaterThan(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Maya")).firstMatch.frame.midX, middle, "the drawn woman is on the right, so her name is too")
        tap("All photos")
        let back = app.buttons[words("Back")].firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(back.frame.midX, middle)
    }

    /// The same language with other digits and another calendar.
    func testEmirates() {
        region = "ar_AE"
        start("new")
        see("Far apart", "AE1 First open")
        app.terminate()
        start("many")
        see("Show Maya your day", "AE2 Main")
        tap("412 days together")
        see("Either of you can change it", "AE3 The date")
        tap("Close")
        tap("All photos")
        see("You and Maya", "AE4 Album")
        tap("Back")
        tap("Settings")
        see("How to add the widget", "AE5 Settings")
        tap("Plus")
        see("side by side", "AE6 Offer")
    }

    /// The day count uses all six Arabic plural forms.
    func testHowDaysAreCounted() {
        for days in [0, 1, 2, 3, 11, 100] {
            start("pair", ["-demoDays", "\(days)"])
            see("Show Maya your day", "P\(days) Days together")
            app.terminate()
        }
    }

    /// Both kinds of digits stay the way they were typed, and both count toward the 30 letters.
    func testTypingArabicDigits() {
        start("together")
        tap("Show Maya your day")
        tap("Take photo")
        type("نلتقي الساعة ٣ أو 4", into: "Up to 30 letters")
        let field = app.textFields[words("Up to 30 letters")].firstMatch
        XCTAssertEqual(field.value as? String, "نلتقي الساعة ٣ أو 4")
        see("Send to Maya", "T1 Both kinds of digits")
        tap("Send to Maya")
        see("Show Maya your day")
        tap("All photos")
        tap("You,")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "نلتقي الساعة ٣ أو 4")).firstMatch.waitForExistence(timeout: 5), "the words changed on the way")
        see("نلتقي الساعة", "T2 The words arrived")
        tap("Close")
        tap("Back")
        tap("Show Maya your day")
        tap("Take photo")
        type(String(repeating: "٥", count: 34), into: "Up to 30 letters")
        XCTAssertEqual(app.textFields[words("Up to 30 letters")].firstMatch.value as? String, String(repeating: "٥", count: 30))
    }

    /// Apple's share sheet draws itself, so this waits longer and keeps a picture and its texts whatever happens.
    private func shareSheet(_ picture: String) {
        XCTAssertTrue(app.otherElements["ActivityListView"].firstMatch.waitForExistence(timeout: 30), "\(picture): no share sheet")
        let isFilled = app.cells.firstMatch.waitForExistence(timeout: 45)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot()), tree = XCTAttachment(string: app.debugDescription)
        (shot.name, tree.name) = (picture, picture + " tree")
        for keep in [shot, tree] { keep.lifetime = .keepAlways; add(keep) }
        XCTAssertTrue(isFilled, "\(picture): the share sheet stayed empty")
    }

    func testSharingTheInvite() {
        start("new")
        tap("Take the first photo")
        tap("Take photo")
        tap("Next")
        type("Leo", into: "Your first name")
        tap("Next")
        tap("Send the invite")
        shareSheet("X1 Share the invite")
    }

    func testSharingTheCopy() {
        start("ended")
        tap("See our photos")
        tap("Copy or delete all photos")
        tap("Save a copy of all photos")
        shareSheet("X2 Share the copy")
    }
}
