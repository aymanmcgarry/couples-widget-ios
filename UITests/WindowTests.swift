import StoreKitTest
import UIKit
import XCTest

/// The app in a small window on iPad, where Apple's three window buttons sit on the top corner. iPad only.
final class WindowTests: ScreenTests {
    private let screen = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUpWithError() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "Only iPads have windows")
        executionTimeAllowance = 600
    }

    override func tearDown() {
        // Back to full size for whatever runs next.
        if let app, app.state == .runningForeground { drag(to: CGVector(dx: 0.999, dy: 0.999)) }
        super.tearDown()
    }

    func testSmallWindow() {
        // Forgets a purchase from an earlier test, so the price page shows. There is no test store on iOS 27.
        if #unavailable(iOS 27), let shop = try? pretendStore() { shop.resetToDefaultState(); shop.clearTransactions() }
        start("together")
        see("Show Maya your day")
        let full = app.windows.firstMatch.frame
        drag(to: CGVector(dx: 0.62, dy: 0.72))
        let small = app.windows.firstMatch.frame
        XCTAssertLessThan(small.width, full.width - 80, "the window didn’t get smaller: \(full) \(small)")
        picture("1 Main", "Show Maya your day")
        tap("All photos")
        picture("2 All photos", "You and Maya")
        tap("Back")
        tap("Settings")
        picture("3 Settings", "Your two faces")
        tap("Plus")
        picture("4 Offer", "side by side")
        tap("Close")
        tap("How to add the widget")
        picture("5 Add the widget", "Press and hold")
        tap("Got it")
        tap("Close")
        tap("Show Maya your day")
        picture("6 Camera", "To Maya")
        tap("Take photo")
        picture("7 A few words", "A few words?")
        app.terminate()
        start("pair")
        tap("8 AM for both of you")
        picture("8 Same hour", "8 AM for both of you")
        tap("Close")
        app.terminate()
        start("new")
        picture("9 First open", "Take the first photo")
    }

    /// Pulls the window by its bottom corner to this part of the screen.
    private func drag(to spot: CGVector) {
        let window = app.windows.firstMatch
        let corner = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1)).withOffset(CGVector(dx: -8, dy: -8))
        corner.press(forDuration: 0.4, thenDragTo: screen.coordinate(withNormalizedOffset: spot))
        Thread.sleep(forTimeInterval: 1.5)
    }

    /// The whole screen, because the window buttons belong to the system and not to the app.
    private func picture(_ name: String, _ text: String) {
        see(text)
        Thread.sleep(forTimeInterval: 0.7)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "Window " + name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
