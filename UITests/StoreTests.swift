import StoreKitTest
import XCTest

/// Takes the pictures for the App Store page, with sample photos that show no faces. Run it by itself:
/// only = SillUITests/StoreTests. The pictures keep their full size (see scripts/save-results.sh).
final class StoreTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = true
        executionTimeAllowance = 420
    }

    private func start(_ more: [String] = []) {
        app.launchArguments = ["-demo", "pair"] + more
        app.launch()
    }

    private func button(_ words: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", words)).firstMatch
    }

    private func tap(_ words: String) {
        XCTAssertTrue(button(words).waitForExistence(timeout: 10), words)
        button(words).tap()
    }

    private func keep(_ name: String) {
        Thread.sleep(forTimeInterval: 1.5)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Store " + name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testStorePictures() {
        start()
        XCTAssertTrue(button("for both of you").waitForExistence(timeout: 10))
        tap("Send a heart")
        keep("main")
        tap("for both of you")
        keep("same hour")
        tap("Close")
        tap("All photos")
        keep("album")
        tap("Back")
        tap("Show Maya your day")
        keep("camera")
        tap("Take photo")
        tap("Draw on the photo")
        tap("Yellow")
        let area = app.descendants(matching: .any)["Drawing area"].firstMatch
        XCTAssertTrue(area.waitForExistence(timeout: 5))
        // A heart in two strokes.
        func at(_ x: Double, _ y: Double) -> XCUICoordinate { area.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
        for side in [-1.0, 1.0] {
            // A drag is a straight line, so many short ones make the curve.
            let points = (0...14).map { step -> (Double, Double) in
                let t = Double(step) / 14 * Double.pi
                let up = 13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t)
                return (0.5 + side * 16 * pow(sin(t), 3) * 0.0135, 0.42 - up * 0.0115)
            }
            for (one, two) in zip(points, points.dropFirst()) { at(one.0, one.1).press(forDuration: 0.01, thenDragTo: at(two.0, two.1)) }
        }
        keep("drawing")
        app.terminate()
        start()
        tap("Show Maya your day")
        tap("Send words without a photo")
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("can’t wait for Friday")
        keep("words")
        app.terminate()
        app.launchArguments = ["-demo", "new"]
        app.launch()
        tap("Try it with an example partner")
        tap("See Maya")
        keep("their side")
    }

    /// The two pictures Apple asks for with the plans, and the page that says both people have it. Needs iOS 26.2.
    func testPlanPictures() throws {
        let shop = try pretendStore()
        shop.resetToDefaultState()
        shop.clearTransactions()
        shop.disableDialogs = true
        // Otherwise every test after this one starts with Plus.
        addTeardownBlock { shop.clearTransactions() }
        start()
        tap("Settings")
        tap("Plus")
        XCTAssertTrue(button("Subscribe for $14.99").waitForExistence(timeout: 15))
        // The price, the period and the word "until" belong together, for each plan.
        func says(_ words: String) -> Bool { app.staticTexts[words].waitForExistence(timeout: 5) }
        XCTAssertTrue(says("$14.99 every year until you cancel in your Apple subscriptions. One payment covers both people."))
        keep("plan yearly")
        tap("$1.99")
        XCTAssertTrue(button("Subscribe for $1.99 a month").waitForExistence(timeout: 5))
        XCTAssertTrue(says("$1.99 every month until you cancel in your Apple subscriptions. One payment covers both people."))
        keep("plan monthly")
        tap("Subscribe for")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'On for you'")).firstMatch.waitForExistence(timeout: 15))
        keep("both of you")
    }
}
