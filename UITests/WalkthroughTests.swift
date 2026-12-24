import StoreKitTest
import XCTest

/// Walks every screen with the pretend iCloud and keeps a picture of each.
final class WalkthroughTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func start(_ scene: String) {
        app.launchArguments = ["-demo", scene]
        app.launch()
    }

    private func see(_ text: String, _ picture: String? = nil, file: StaticString = #filePath, line: UInt = #line) {
        let element = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Didn’t see “\(text)”", file: file, line: line)
        guard let picture else { return }
        Thread.sleep(forTimeInterval: 0.7)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = picture
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", label)).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10), "No button “\(label)”", file: file, line: line)
        for _ in 0..<4 where !button.isHittable { app.swipeUp() }
        button.tap()
    }

    private func type(_ text: String, into label: String) {
        let field = app.textFields[label].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText(text)
    }

    func testStartAndInvite() {
        start("new")
        see("Far apart", "01 First open")
        tap("Take the first photo")
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if allow.waitForExistence(timeout: 2) { allow.tap() }
        see("First photo", "03 Take the first photo")
        tap("Take photo")
        type("hi from here", into: "Up to 30 letters")
        see("A few words", "04 Add a few words")
        tap("Next")
        see("Who’s it from")
        type("Leo", into: "Your first name")
        see("Who’s it from", "05 Say who it's from")
        tap("Next")
        see("Now invite", "06 Invite your person")
        tap("Not yet")
        see("Saving them", "07 Waiting for them")
    }

    func testFindTheMessage() {
        start("new")
        tap("I got an invite")
        see("in the message", "09 If they open the app first")
        tap("Start my own instead")
        see("Far apart")
    }

    func testJoin() {
        start("invited")
        see("Leo sent you a photo")
        type("Maya", into: "Your first name")
        see("Leo sent you a photo", "10 Say yes")
        tap("Join Leo")
        see("From Leo", "11 The photo opens")
        tap("Put it on my Home Screen")
        see("Know the moment", "12 Allow notifications")
        tap("Continue")
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if allow.waitForExistence(timeout: 5) { allow.tap() }
        see("Three taps", "13 Add the widget")
        tap("Got it")
        see("Show Leo your day", "15 Answer")
    }

    func testMainAndPhotos() {
        start("many")
        see("Show Maya your day", "17 Main screen")
        tap("All photos")
        see("You and Maya", "19 All photos")
        for _ in 0..<12 where !app.buttons["See Plus"].isHittable { app.swipeUp() }
        see("34 older photos", "19b Older photos")
        tap("Back")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'miss you'")).firstMatch.tap()
        see("From Maya", "20 One photo")
        tap("Delete")
        see("both phones", "20b Delete")
    }

    func testSendAnother() {
        start("together")
        tap("Show Maya your day")
        tap("Take photo")
        type("on my way home", into: "Up to 30 letters")
        see("Send to Maya", "17b Send another")
        tap("Send to Maya")
        see("Show Maya your day")
        tap("All photos")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'You'")).firstMatch.waitForExistence(timeout: 5))
    }

    func testReportAndBlock() {
        start("together")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'miss you'")).firstMatch.tap()
        tap("Report this photo")
        tap("It’s bullying")
        see("Also block Maya", "26 Report a photo")
        tap("Send report")
        see("Far apart", "26b After reporting and blocking")
        tap("I got an invite")
    }

    func testCoveredPhoto() {
        start("covered")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Covered photo'")).firstMatch.tap()
        see("This may be sensitive", "27 Covered photo")
        tap("Show it")
        see("miss you")
    }

    func testSettingsStopAndBlock() {
        start("together")
        tap("Settings")
        see("How to add the widget", "25 Settings")
        tap("Contact us")
        see("Email us", "30 Contact us")
        tap("Close")
        tap("Your two faces")
        see("Only changes the drawing", "25b Faces")
        app.buttons.matching(NSPredicate(format: "label == 'Close'")).firstMatch.tap()
        tap("Privacy and terms")
        see("Where your photos go", "25c Privacy and terms")
        app.buttons.matching(NSPredicate(format: "label == 'Close'")).firstMatch.tap()
        tap("Block Maya")
        see("Sharing stops right away", "29 Block")
        tap("Cancel")
        tap("Stop sharing")
        see("No more photos can be sent", "28 Stop sharing")
        app.buttons.matching(NSPredicate(format: "label == 'Stop sharing'")).allElementsBoundByIndex.last?.tap()
        see("See our photos", "28b After stopping")
    }

    func testProblems() {
        start("offline")
        see("waiting for a signal", "33 No signal")
        app.terminate()
        start("ended")
        see("Sharing has", "35 They stopped sharing")
        app.terminate()
        start("signedOut")
        tap("Take the first photo")
        see("Sign in to", "32 Not signed in")
    }

    func testPlusUnlocksEverything() throws {
        let shop = try SKTestSession(configurationFileNamed: "Plus")
        shop.resetToDefaultState()
        shop.clearTransactions()
        shop.disableDialogs = true
        start("many")
        tap("Settings")
        tap("Plus")
        see("$14.99", "21 The offer")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS '$1.99'")).firstMatch.exists)
        tap("Get Plus for you and Maya")
        see("On for you", "22 You both have it")
        tap("Done")
        see("Both of you")
        app.buttons.matching(NSPredicate(format: "label == 'Close'")).firstMatch.tap()
        tap("All photos")
        see("You and Maya")
        for _ in 0..<14 { app.swipeUp(velocity: .fast) }
        XCTAssertFalse(app.buttons["See Plus"].exists)
    }
}
