import StoreKitTest
import XCTest

/// Apple's test store. On iPad it sometimes can't find its file right after another test used it, so it gets a few tries.
func pretendStore() throws -> SKTestSession {
    for _ in 0..<5 {
        if let store = try? SKTestSession(configurationFileNamed: "Plus") { return store }
        Thread.sleep(forTimeInterval: 2)
    }
    return try SKTestSession(configurationFileNamed: "Plus")
}

/// The test store as new, with prices and nothing bought. Without it, prices only load when an earlier test left a store behind.
@discardableResult
func freshStore() throws -> SKTestSession {
    let shop = try pretendStore()
    shop.resetToDefaultState()
    shop.clearTransactions()
    return shop
}

/// What every screen test needs. The texts are given in English; ArabicTests looks up the Arabic ones.
class ScreenTests: XCTestCase {
    var app: XCUIApplication!
    var problems: [String] = []
    /// What each photographed screen said. See ScreenWords.swift.
    var seenScreens: [String: [String]] = [:]

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        problems = []
        seenScreens = [:]
        if checksAccess { executionTimeAllowance = 600 }
    }

    /// What the screen looked like when something went wrong.
    override func record(_ issue: XCTIssue) {
        var issue = issue
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "failed " + name.filter(\.isLetter)
        shot.lifetime = .keepAlways
        issue.add(shot)
        super.record(issue)
    }

    override func tearDown() {
        keepSeenScreens()
        guard !problems.isEmpty else { return }
        let note = XCTAttachment(string: problems.joined(separator: "\n"))
        note.name = "problems " + name.filter(\.isLetter)
        note.lifetime = .keepAlways
        add(note)
        XCTFail("Problems on the screens: " + problems.joined(separator: "; "))
    }

    /// Texts on the screen that contain all of these words.
    func has(_ parts: String...) -> NSPredicate { NSCompoundPredicate(andPredicateWithSubpredicates: parts.map { NSPredicate(format: "label CONTAINS[c] %@", $0) }) }
    func begins(_ text: String) -> NSPredicate { NSPredicate(format: "label BEGINSWITH[c] %@", text) }
    /// The whole text of a button or field.
    func words(_ text: String) -> String { text }

    func start(_ scene: String, _ more: [String] = []) {
        // Notifications are on unless a test says otherwise. Whether iOS was already asked depends on the tests that ran before.
        // The same moment every time: half past two in Chicago, half past nine in the evening in Madrid.
        app.launchEnvironment["TZ"] = "America/Chicago"
        app.launchArguments = ["-demoNow", "1797453000", "-demo", scene] + (more.contains("-demoAlerts") ? [] : ["-demoAlerts", "YES"]) + more
        app.launch()
    }

    /// Apple's own check for weak contrast, tiny buttons, cut-off text and unnamed buttons.
    func audit(_ page: String) {
        try? app.performAccessibilityAudit { issue in
            let element = issue.element
            // Words over a photo sit on a dark shade that the check can't measure.
            if issue.auditType == .contrast, element?.label.contains("miss you") == true || element?.label.contains("From ") == true { return true }
            self.problems.append("\(page): \(issue.compactDescription) [\(element.map { $0.label.isEmpty ? "unnamed, type \($0.elementType.rawValue), \($0.frame.integral)" : String($0.label.prefix(60)) } ?? "no element")]")
            return true
        }
    }

    func see(_ text: String, _ picture: String? = nil, file: StaticString = #filePath, line: UInt = #line) {
        let element = app.descendants(matching: .any).matching(has(text)).firstMatch
        let isThere = element.waitForExistence(timeout: 10)
        if !isThere {
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "failed, no " + text
            shot.lifetime = .keepAlways
            add(shot)
        }
        XCTAssertTrue(isThere, "Didn’t see “\(text)”", file: file, line: line)
        guard let picture else { return }
        Thread.sleep(forTimeInterval: 0.7)
        let screen = app.screenshot(), shot = XCTAttachment(screenshot: screen)
        shot.name = (self is ArabicTests ? "ar " : "") + picture
        shot.lifetime = .keepAlways
        add(shot)
        look(at: picture)
        compare(picture, screen)
    }

    /// Checks a screen that was just photographed.
    func look(at picture: String) {
        if checksAccess { audit(picture) }
    }

    /// Slow, so only when asked for. Off for runs in other languages and text sizes, which are for the pictures.
    var checksAccess = ProcessInfo.processInfo.environment["AUDIT"] == "1"

    /// The screen with this button is in front again. A text alone proves nothing: it is also there while another screen covers it.
    func inFront(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let buttons = app.buttons.matching(begins(label))
        for _ in 0..<20 {
            if buttons.allElementsBoundByIndex.contains(where: \.isHittable) { return }
            Thread.sleep(forTimeInterval: 0.3)
        }
        XCTFail("The screen with “\(label)” is still covered", file: file, line: line)
    }

    func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons.matching(begins(label)).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10), "No button “\(label)”", file: file, line: line)
        // A screen that is still opening needs a moment. Swiping there can press whatever is under the finger.
        let ready = Date(timeIntervalSinceNow: 3)
        while !button.isHittable, Date() < ready { Thread.sleep(forTimeInterval: 0.2) }
        var swipes = 0
        while swipes < 4, !button.isHittable { app.swipeUp(); swipes += 1 }
        button.tap()
    }

    /// A button in the question on top of everything else.
    func answer(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.alerts.buttons[words(label)].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10), "No answer “\(label)”", file: file, line: line)
        button.tap()
    }

    func type(_ text: String, into label: String) {
        let field = app.textFields[words(label)].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText(text)
    }
}
