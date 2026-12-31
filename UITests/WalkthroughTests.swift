import StoreKitTest
import XCTest

/// Walks every screen with the pretend iCloud and keeps a picture of each. ArabicTests runs all of these again in Arabic.
class WalkthroughTests: ScreenTests {
    func testANewName() {
        start("together")
        tap("Settings")
        tap("Your name")
        let field = app.alerts.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 12) + "Sam")
        see("Your person sees this", "25d Your name")
        XCTAssertEqual(field.value as? String, "Sam")
        answer("Save")
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", words("Your name"), "Sam")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Settings should show the new name")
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
        tap("Make a new link")
        see("stop working", "07b Make a new link")
        answer("Cancel")
        see("Saving them")
    }

    /// Everything a person with one phone and no partner can try, reviewers included.
    func testExamplePartner() {
        start("new")
        tap("Try it with an example partner")
        see("This is an example", "02 Example partner")
        app.buttons.matching(has("for both of you")).firstMatch.tap()
        see("same hour of your days", "02b Example, same hour")
        tap("Close")
        tap("Show Maya your day")
        tap("Take photo")
        type("hi from here", into: "Up to 30 letters")
        tap("Send to Maya")
        see("wish you were here", "02c Example, the answer")
        tap("See Maya’s side")
        see("On Maya’s Home Screen", "02d Example, their side")
        tap("Back")
        app.buttons.matching(has("wish you were here")).firstMatch.tap()
        tap("Report this photo")
        tap("Something else")
        tap("Send report")
        see("no report was sent", "02e Example, report")
        tap("Done")
        tap("Close")
        tap("Leave the example")
        see("Far apart")
        XCTAssertFalse(app.buttons[words("See our photos")].exists, "nothing from the example stays")
    }

    func testFindTheMessage() {
        start("new")
        tap("I got an invite")
        see("in the message", "09 If they open the app first")
        tap("Start my own instead")
        see("Far apart")
    }

    func testJoin() {
        start("invited", ["-demoAlerts", "NO"])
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
        see("Put it on your", "13 Add the widget")
        tap("Got it")
        see("Show Leo your day", "15 Answer")
    }

    func testMainAndPhotos() {
        start("many")
        see("Show Maya your day", "17 Main screen")
        tap("All photos")
        see("You and Maya", "19 All photos")
        for _ in 0..<12 where !app.buttons[words("See Plus")].isHittable { app.swipeUp() }
        see("34 older photos", "19b Older photos")
        tap("Back")
        app.buttons.matching(has("miss you")).firstMatch.tap()
        see("From Maya", "20 One photo")
        tap("Send a heart")
        see("Take the heart back", "20c With a heart")
        tap("Take the heart back")
        XCTAssertTrue(app.buttons[words("Send a heart")].waitForExistence(timeout: 5))
        tap("Delete")
        see("both phones", "20b Delete")
        answer("Cancel")
        see("From Maya")
        tap("Delete")
        answer("Delete")
        see("Show Maya your day")
    }

    func testSameHour() {
        start("pair")
        see("for both of you", "17d Same hour on the main screen")
        app.buttons.matching(has("for both of you")).firstMatch.tap()
        see("7 hours apart", "17e Same hour")
        tap("Close")
        tap("All photos")
        see("Same hour", "19c Same hour in all photos")
        app.buttons.matching(has("8:05", "8:20")).firstMatch.tap()
        see("7 hours apart")
    }

    func testHeartFromYourPerson() {
        start("many")
        see("sent a heart for your photo", "18 A heart for your photo")
        tap("Maya sent a heart")
        see("From you", "18b Your photo with a heart")
        // The main screen behind this one has the same button for her photo, so look only for one that can be tapped.
        XCTAssertFalse(app.buttons.matching(begins("Send a heart")).allElementsBoundByIndex.contains { $0.isHittable }, "nobody hearts their own photo")
        tap("Close")
        see("Show Maya your day")
        XCTAssertFalse(app.buttons[words("Maya sent a heart for your photo")].exists, "it is news once")
    }

    func testTogetherSince() {
        start("together")
        see("Show Maya your day")
        XCTAssertFalse(app.buttons.matching(has("days together")).firstMatch.exists)
        tap("Settings")
        tap("Together since")
        see("Since today", "24 Together since")
        tap("Save")
        tap("Close")
        see("Since today", "24b The first day")
        app.terminate()
        start("many")
        tap("412 days together")
        see("Either of you can change it", "24c Change the date")
        tap("Remove the date")
        see("Show Maya your day")
        XCTAssertFalse(app.buttons[words("412 days together")].exists)
    }

    func testDrawOnAPhoto() {
        start("together")
        tap("Show Maya your day")
        tap("Take photo")
        tap("Draw on the photo")
        let area = app.descendants(matching: .any)[words("Drawing area")].firstMatch
        XCTAssertTrue(area.waitForExistence(timeout: 5))
        func line(_ from: CGVector, _ to: CGVector) {
            area.coordinate(withNormalizedOffset: from).press(forDuration: 0.05, thenDragTo: area.coordinate(withNormalizedOffset: to))
        }
        tap("Yellow")
        line(CGVector(dx: 0.2, dy: 0.3), CGVector(dx: 0.7, dy: 0.4))
        XCTAssertTrue(app.buttons[words("Undo")].isEnabled)
        tap("Undo")
        XCTAssertFalse(app.buttons[words("Undo")].isEnabled)
        line(CGVector(dx: 0.2, dy: 0.5), CGVector(dx: 0.7, dy: 0.3))
        see("Draw on it", "04b Draw on it")
        tap("Done")
        tap("Send to Maya")
        see("Show Maya your day")
    }

    func testWordsWithoutAPhoto() {
        start("together")
        tap("Show Maya your day")
        tap("Send words without a photo")
        type("can’t wait for Friday", into: "Up to 30 letters")
        see("Send to Maya", "17c Words without a photo")
        tap("Send to Maya")
        see("Show Maya your day")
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
        XCTAssertTrue(app.buttons.matching(begins("You")).firstMatch.waitForExistence(timeout: 5))
    }

    func testReportAndBlock() {
        start("together")
        app.buttons.matching(has("miss you")).firstMatch.tap()
        tap("Report this photo")
        tap("It’s bullying")
        see("Also block Maya", "26 Report a photo")
        tap("Send report")
        see("Far apart", "26b After reporting and blocking")
        tap("I got an invite")
    }

    func testCoveredPhoto() {
        start("covered")
        app.buttons.matching(has("Covered photo")).firstMatch.tap()
        see("This may be sensitive", "27 Covered photo")
        tap("Show it")
        see("miss you")
        inFront("Save to Photos")
        inFront("Send a heart")
    }

    func testSettingsStopAndBlock() {
        executionTimeAllowance = 420
        start("together")
        tap("Settings")
        see("How to add the widget", "25 Settings")
        tap("Contact us")
        see("Email us", "30 Contact us")
        tap("Close")
        tap("Your two faces")
        see("Only changes the drawing", "25b Faces")
        app.buttons.matching(NSPredicate(format: "label == %@", words("Close"))).firstMatch.tap()
        tap("Privacy and terms")
        see("Where your photos go", "25c Privacy and terms")
        app.buttons.matching(NSPredicate(format: "label == %@", words("Close"))).firstMatch.tap()
        tap("Block Maya")
        see("Sharing stops right away", "29 Block")
        tap("Cancel")
        tap("Stop sharing")
        see("No more photos can be sent", "28 Stop sharing")
        app.buttons.matching(NSPredicate(format: "label == %@", words("Stop sharing"))).allElementsBoundByIndex.last?.tap()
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
        app.terminate()
        start("cameraOff")
        tap("Take the first photo")
        see("The camera", "31 Camera is off")
        app.terminate()
        start("cameraNew")
        tap("Take the first photo")
        see("iOS asks you next", "31b Before the camera question")
        tap("Continue")
        inFront("Take photo")
        app.terminate()
        start("usedLink")
        type("Maya", into: "Your first name")
        tap("Join Leo")
        see("already used", "34 Used link")
        app.terminate()
        start("waiting", ["-demoAlerts", "NO"])
        see("Tell me when they join")
        tap("Settings")
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label ENDSWITH %@", words("Notifications"), words("Off"))).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Notifications should say Off")
    }

    func testPlusUnlocksEverything() throws {
        let shop = try freshStore()
        shop.disableDialogs = true
        // Otherwise every test after this one starts with Plus.
        addTeardownBlock { shop.clearTransactions() }
        start("many")
        tap("Settings")
        tap("Plus")
        see("$14.99", "21 The offer")
        XCTAssertTrue(app.buttons.matching(has("$1.99")).firstMatch.exists)
        tap("Subscribe for")
        see("On for you", "22 You both have it")
        tap("Done")
        see("Both of you")
        app.buttons.matching(NSPredicate(format: "label == %@", words("Close"))).firstMatch.tap()
        tap("All photos")
        see("You and Maya")
        for _ in 0..<14 { app.swipeUp(velocity: .fast) }
        XCTAssertFalse(app.buttons[words("See Plus")].exists)
    }

    /// Someone who subscribes while trying the example has Plus when they start for real, without reopening the app.
    func testPlusBoughtInTheExampleStaysOn() throws {
        executionTimeAllowance = 300
        let shop = try freshStore()
        shop.disableDialogs = true
        // Otherwise every test after this one starts with Plus.
        addTeardownBlock { shop.clearTransactions() }
        start("new")
        tap("Try it with an example partner")
        tap("Settings")
        tap("Plus")
        tap("Subscribe for")
        see("On for you")
        tap("Done")
        see("Both of you")
        app.buttons.matching(NSPredicate(format: "label == %@", words("Close"))).firstMatch.tap()
        tap("Leave the example")
        tap("Take the first photo")
        tap("Take photo")
        type("hi from here", into: "Up to 30 letters")
        tap("Next")
        type("Leo", into: "Your first name")
        tap("Next")
        tap("Not yet")
        tap("Settings")
        tap("Plus")
        see("Plus is on", "22b Plus from the example")
    }

    // MARK: Odd situations

    func testLargestText() throws {
        let shop = try freshStore()
        defer { shop.clearTransactions() }
        checksAccess = false
        let large = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        start("new", large)
        see("Far apart", "L1 First open, largest text")
        app.terminate()
        start("together", large)
        see("Show Maya your day", "L2 Main, largest text")
        tap("Settings")
        see("Your name", "L3 Settings, largest text")
        tap("Plus")
        see("side by side", "L4 Offer, largest text")
        let close = app.buttons.matching(NSPredicate(format: "label == %@", words("Close"))).allElementsBoundByIndex
        XCTAssertTrue(close.contains { $0.isHittable })
        for _ in 0..<6 { app.swipeUp() }
        see("Restore", "L5 Offer, largest text, end")
    }

    func testLongAndUnusualNames() {
        checksAccess = false
        for (index, name) in ["Maximiliana-Rosalind", "محمد عبد الرحمن", "👩‍❤️‍👨🎉🚲"].enumerated() {
            start("together", ["-demoPartner", name, "-demoWords", index == 1 ? "أفتقدك كثيرا يا حبيبي" : "WWWWWWWWWW WWWWWWWWWW WWWWWWWW"])
            see("your day", "N\(index + 1) Unusual name")
            tap("All photos")
            see("You and", "N\(index + 1)b Album")
            app.terminate()
        }
    }

    /// Free, also for photos that need Plus to open, and without a partner.
    func testCopyingAndDeletingAllPhotos() {
        start("ended")
        tap("See our photos")
        tap("Copy or delete all photos")
        see("Free, always", "35 Copy or delete everything")
        tap("Save a copy of all photos")
        let sheet = app.otherElements["ActivityListView"].firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: 20), "no share sheet")
        see("Sill photos", "36 The copy is ready")
        app.terminate()
        start("many")
        tap("Settings")
        tap("Copy or delete all photos")
        tap("Delete all photos")
        see("can’t be undone", "37 Delete everything")
        answer("Delete all photos")
        see("Send feedback")
        app.buttons.matching(NSPredicate(format: "label == %@", words("Close"))).firstMatch.tap()
        see("Nothing here yet")
    }

    func testTappingSendTwiceSendsOnce() {
        start("together")
        tap("Show Maya your day")
        tap("Take photo")
        let send = app.buttons.matching(begins("Send to Maya")).firstMatch
        XCTAssertTrue(send.waitForExistence(timeout: 10))
        send.doubleTap()
        tap("All photos")
        see("You and Maya")
        let mine = app.buttons.matching(begins("You,")).count
        XCTAssertEqual(mine, 4, "three of Leo’s photos and one new one")
    }

    func testClosingTheAppKeepsAnUnfinishedPhoto() {
        start("new", ["-demoKeep", "YES"])
        tap("Take the first photo")
        tap("Take photo")
        type("half written", into: "Up to 30 letters")
        // The test types and closes faster than any hand. On a busy Mac the last letters came after the end.
        Thread.sleep(forTimeInterval: 1)
        app.terminate()
        start("new", ["-demoKeep", "YES"])
        XCTAssertTrue(app.textFields[words("Up to 30 letters")].waitForExistence(timeout: 10))
        XCTAssertEqual(app.textFields[words("Up to 30 letters")].value as? String, "half written")
        tap("Back")
        tap("Close")
        inFront("Take the first photo")
    }

    /// Three hundred taps in random places, the same ones each time. Nothing may crash or get stuck.
    func testRandomTapping() {
        executionTimeAllowance = 600
        start("together")
        see("Show Maya your day")
        var number: UInt64 = 7
        func next() -> Double { number = number &* 6364136223846793005 &+ 1442695040888963407; return Double(number >> 33) / Double(1 << 31) }
        for _ in 0..<300 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.05 + next() * 0.9, dy: 0.08 + next() * 0.86)).tap()
            if app.state != .runningForeground {
                XCTAssertNotEqual(app.state, .notRunning, "the app crashed")
                app.activate()
            }
        }
        app.terminate()
        start("together")
        see("Show Maya your day")
    }

    func testPlusCoversThePartnerWithoutBuying() {
        start("plus")
        tap("Settings")
        see("Both of you")
        tap("Plus")
        see("On for you")
        tap("See the newest frame and ideas")
        see("Newest", "P1 New each month")
        tap("See the ideas")
        see("first thing you see", "P2 Photo ideas")
        XCTAssertFalse(app.buttons.matching(begins("Subscribe for")).firstMatch.exists)
    }

    func testFramesAndIdeas() throws {
        let shop = try freshStore()
        defer { shop.clearTransactions() }
        start("plus")
        see("Show Maya your day", "P3 Main with a frame")
        tap("All photos")
        see("You and Maya", "P4 Photos with and without a frame")
        tap("Back")
        tap("Show Maya your day")
        tap("Photo idea")
        see("What’s on your desk", "P5 Photo idea")
        tap("Take photo")
        tap("Photo frame")
        tap("First light")
        see("A few words?", "P6 Picked a frame")
        app.terminate()
        // Without Plus, picking a frame opens the offer and loses nothing.
        start("together")
        tap("Show Maya your day")
        tap("Take photo")
        tap("Photo frame")
        tap("First light")
        see("New each month")
        Thread.sleep(forTimeInterval: 1.5) // The keyboard has to be gone, and the page has to fill its place.
        see("New each month", "P7 Offer from a frame")
        tap("Close")
        inFront("Send to Maya")
    }

    /// The offer opens by itself once ever: after the first photo sent back, never before and never again.
    func testOfferOpensOnceByItself() throws {
        executionTimeAllowance = 360
        let shop = try freshStore()
        let offer = app.buttons.matching(begins("Subscribe for")).firstMatch
        start("answer", ["-demoKeep", "YES"])
        see("Show Maya your day")
        XCTAssertFalse(offer.waitForExistence(timeout: 5), "opened before anything was sent")
        tap("Show Maya your day")
        tap("Close")
        XCTAssertFalse(offer.waitForExistence(timeout: 5), "opened after closing the camera without sending")
        sendAPhoto()
        XCTAssertTrue(offer.waitForExistence(timeout: 15), "didn’t open after the first photo sent back")
        see("$14.99", "21b The offer, by itself")
        XCTAssertTrue(app.buttons[words("Close")].firstMatch.isHittable)
        tap("Close")
        see("Show Maya your day")
        sendAPhoto()
        XCTAssertFalse(offer.waitForExistence(timeout: 13), "opened a second time")
        app.terminate()
        start("answer", ["-demoKeep", "YES"])
        sendAPhoto()
        XCTAssertFalse(offer.waitForExistence(timeout: 13), "opened again after a restart")
    }

    private func sendAPhoto() {
        tap("Show Maya your day")
        tap("Take photo")
        tap("Send to Maya")
    }

    func testCancelledPurchaseIsCalm() async throws {
        let shop = try freshStore()
        try await shop.setSimulatedError(.generic(.userCancelled), forAPI: .purchase)
        await MainActor.run {
            start("many")
            tap("Settings")
            tap("Plus")
            tap("Subscribe for")
            see("side by side")
            XCTAssertFalse(app.descendants(matching: .any).matching(has("go through")).firstMatch.waitForExistence(timeout: 2))
        }
    }
}
