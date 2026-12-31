import StoreKitTest
import XCTest

/// The steps beside the usual path: every choice on the camera, offer, photo, main and settings screens has a picture after it.
/// `ScreenWords.swift` compares them all with the ones that were looked at last.
final class DetailTests: ScreenTests {
    /// The one on top, when a screen behind it has the same button.
    private func tapTop(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let same = app.buttons.matching(NSPredicate(format: "label == %@", label))
        XCTAssertTrue(same.firstMatch.waitForExistence(timeout: 10), "No button “\(label)”", file: file, line: line)
        for attempt in 0..<25 {
            if let top = same.allElementsBoundByIndex.last(where: { $0.isHittable }) { return top.tap() }
            // Below the edge on a small iPhone.
            if attempt > 14, attempt.isMultiple(of: 5) { app.swipeUp() }
            Thread.sleep(forTimeInterval: 0.2)
        }
        XCTFail("“\(label)” can’t be tapped", file: file, line: line)
    }

    /// The first photo with these words that nothing covers. The main screen under the album has photos with the same words.
    private func tapPhoto(_ which: NSPredicate, _ position: Int = 0, file: StaticString = #filePath, line: UInt = #line) {
        let photos = app.buttons.matching(which)
        XCTAssertTrue(photos.firstMatch.waitForExistence(timeout: 10), "No such photo", file: file, line: line)
        for _ in 0..<15 {
            let open = photos.allElementsBoundByIndex.filter(\.isHittable)
            if open.count > position { return open[position].tap() }
            Thread.sleep(forTimeInterval: 0.2)
        }
        XCTFail("The photo can’t be tapped", file: file, line: line)
    }

    /// Apple may ask for the account before it looks for purchases. A simulator has none.
    private func skipSignIn() {
        let question = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        if question.waitForExistence(timeout: 4) { question.buttons.firstMatch.tap() }
    }

    private func gone(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        let element = app.descendants(matching: .any).matching(has(text)).firstMatch
        XCTAssertTrue(element.waitForNonExistence(timeout: 5), "“\(text)” is still there", file: file, line: line)
    }

    /// Really on the screen, not below its edge on a small iPhone.
    private func onScreen(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        let words = app.staticTexts.matching(has(text)).firstMatch
        for _ in 0..<15 {
            if words.exists, words.isHittable, app.frame.contains(words.frame) { return }
            Thread.sleep(forTimeInterval: 0.2)
        }
        XCTFail("“\(text)” is below the edge", file: file, line: line)
    }

    private func draw(_ color: String) {
        tap("Draw on the photo")
        let area = app.descendants(matching: .any)["Drawing area"].firstMatch
        XCTAssertTrue(area.waitForExistence(timeout: 5))
        tap(color)
        area.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.3)).press(forDuration: 0.05, thenDragTo: area.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.45)))
        tap("Done")
    }

    // MARK: Taking a photo

    func testTheCameraWithoutPlus() {
        start("together")
        tap("Show Maya your day")
        see("To Maya", "C1 The camera without Plus")
        tap("Flash off")
        see("Flash on", "C1b Flash on")
        tap("Close")
        inFront("Show Maya your day")
    }

    func testADrawingIsSent() {
        start("together")
        tap("Show Maya your day")
        tap("Take photo")
        draw("Yellow")
        type("look here", into: "Up to 30 letters")
        tap("Send to Maya")
        tap("All photos")
        see("You and Maya", "C2 The drawing in the album")
        tapPhoto(begins("You, "))
        see("From you", "C2b The drawing, large")
    }

    /// Going back to the camera starts over with the photo, but keeps the words.
    func testAnotherPhotoStartsClean() {
        start("plus")
        tap("Show Maya your day")
        tap("Take photo")
        draw("Red")
        tap("Photo frame")
        tap("First light")
        type("the same words", into: "Up to 30 letters")
        tap("Back")
        see("To Maya", "C3 Back at the camera")
        tap("Take photo")
        see("A few words?", "C3b Another photo")
        tap("Send to Maya")
        tap("All photos")
        see("You and Maya", "C3c The other photo in the album")
    }

    /// Closing the app right after taking a photo, before writing anything.
    func testAPhotoWithoutWordsIsKept() {
        start("together", ["-demoKeep", "YES"])
        tap("Show Maya your day")
        tap("Take photo")
        inFront("Send to Maya")
        app.terminate()
        // The photo is back by itself.
        start("together", ["-demoKeep", "YES"])
        inFront("Send to Maya")
        tap("Back")
        tap("Close")
        inFront("Show Maya your day")
    }

    func testAFrameIsSent() {
        start("plus")
        tap("Show Maya your day")
        tap("Take photo")
        tap("Photo frame")
        tap("First light")
        tap("Send to Maya")
        tap("All photos")
        see("You and Maya", "C4 The frame in the album")
        tap("Back")
        tap("Show Maya your day")
        tap("Take photo")
        tap("Photo frame")
        tap("First light")
        tap("Photo frame")
        tap("No frame")
        see("A few words?", "C4b No frame after all")
    }

    func testTheNextIdea() {
        start("plus")
        tap("Show Maya your day")
        see("Photo idea", "C5 The first idea")
        tap("Photo idea")
        tap("Photo idea")
        see("Photo idea", "C5b The third idea")
    }

    /// Closing the app keeps the drawing, the words and the frame.
    func testAnUnfinishedPhotoComesBackWhole() {
        start("plus", ["-demoKeep", "YES"])
        tap("Show Maya your day")
        tap("Take photo")
        // The drawing comes after the words, because writing saves everything once more.
        type("half written", into: "Up to 30 letters")
        draw("Blue")
        tap("Photo frame")
        tap("First light")
        app.terminate()
        start("plus", ["-demoKeep", "YES"])
        see("A few words?", "C6 The unfinished photo is back")
        tap("Back")
        tap("Close")
        inFront("Show Maya your day")
        app.terminate()
        start("plus", ["-demoKeep", "YES"])
        see("Show Maya your day")
        XCTAssertFalse(app.textFields["Up to 30 letters"].waitForExistence(timeout: 3), "a photo that was given up came back")
    }

    func testWordsStopAtThirtyLetters() {
        start("together")
        tap("Show Maya your day")
        tap("Take photo")
        type("1234567890123456789012345678901234567890", into: "Up to 30 letters")
        XCTAssertEqual(app.textFields["Up to 30 letters"].value as? String, "123456789012345678901234567890")
    }

    func testTheFirstPhotoAndTheName() {
        start("new")
        see("Far apart")
        tap("Take the first photo")
        tap("Take photo")
        see("A few words?", "C7 The first photo")
        tap("Next")
        see("Who’s it from", "C7b No name yet")
        tap("Back")
        see("A few words?")
        app.terminate()
        // Someone who starts again finds their name filled in.
        start("ended")
        tap("Invite someone")
        see("Far apart", "C8 Starting again")
        tap("See our photos")
        see("Your photos", "C8b Photos without a partner")
        tap("Back")
        tap("Take the first photo")
        tap("Take photo")
        tap("Next")
        XCTAssertTrue(app.textFields["Your first name"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.textFields["Your first name"].value as? String, "Leo")
    }

    func testWithoutACamera() {
        start("cameraOff")
        tap("Take the first photo")
        tap("Send words without a photo")
        see("A few words?", "C9 Words with the camera off")
        tap("Back")
        see("The camera")
        tap("Close")
        inFront("Take the first photo")
    }

    /// From Apple's own picker, which shows the simulator's sample photos.
    func testPickingAPhoto() {
        start("together")
        tap("Show Maya your day")
        tap("Pick a photo")
        let photos = app.images.matching(NSPredicate(format: "label BEGINSWITH 'Photo, '"))
        XCTAssertTrue(photos.firstMatch.waitForExistence(timeout: 30), "Apple’s picker shows no photos")
        // The picker belongs to another app, so its photos never count as tappable: press the middle of one instead.
        Thread.sleep(forTimeInterval: 2)
        photos.element(boundBy: photos.count / 2).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["Send to Maya"].waitForExistence(timeout: 20), "the picked photo didn’t arrive")
        tap("Send to Maya")
        see("Show Maya your day")
    }

    /// Someone with Plus who has no partner yet: ideas are for later photos.
    func testPlusBeforeTheFirstPhoto() async throws {
        let shop = try freshStore()
        addTeardownBlock { shop.clearTransactions() }
        _ = try await shop.buyProduct(identifier: "sill.plus.yearly")
        await MainActor.run {
            start("waiting")
            tap("Settings")
            tap("Plus")
            see("Plus is on")
            app.terminate()
            start("new")
            tap("Take the first photo")
            see("First photo")
            XCTAssertFalse(app.buttons.matching(begins("Photo idea")).firstMatch.waitForExistence(timeout: 4))
        }
    }

    func testTheNameThatWasTyped() {
        start("new")
        tap("Take the first photo")
        tap("Take photo")
        tap("Next")
        type("Oskar", into: "Your first name")
        tap("Next")
        see("Now invite")
        tap("Not yet")
        tap("Settings")
        see("Oskar")
        XCTAssertTrue(app.buttons.matching(begins("Your name, Oskar")).firstMatch.exists)
    }

    /// While a photo is on its way nothing says that there is no signal.
    func testNoNoteWhileSending() {
        start("slow")
        tap("Show Maya your day")
        tap("Take photo")
        tap("Send to Maya")
        see("Show Maya your day")
        XCTAssertFalse(app.staticTexts.matching(has("waiting for a signal")).firstMatch.waitForExistence(timeout: 5))
    }

    // MARK: Buying

    private func openOffer(_ scene: String = "together", _ more: [String] = []) {
        start(scene, more)
        tap("Settings")
        tap("Plus")
        XCTAssertTrue(app.buttons.matching(begins("Subscribe for")).firstMatch.waitForExistence(timeout: 15))
    }

    func testThePlanThatWasPickedIsBought() throws {
        executionTimeAllowance = 420
        for (price, product, period) in [("$1.99", "sill.plus.monthly", "a month"), ("$14.99", "sill.plus.yearly", "a year")] {
            let shop = try freshStore()
            shop.disableDialogs = true
            addTeardownBlock { shop.clearTransactions() }
            openOffer()
            tap("$1.99")
            see("Subscribe for $1.99", period == "a month" ? "B1 The monthly plan" : nil)
            if period == "a year" { tap("$14.99") }
            tap("Subscribe for \(price) \(period)")
            see("On for you")
            XCTAssertEqual(shop.allTransactions().map(\.productIdentifier), [product])
            app.terminate()
        }
    }

    func testAPurchaseThatFailsOrWaits() async throws {
        let shop = try freshStore()
        shop.disableDialogs = true
        try await shop.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .purchase)
        await MainActor.run {
            openOffer()
            tap("Subscribe for")
            see("The purchase didn’t go through", "B2 It didn’t go through")
            onScreen("The purchase didn’t go through")
            app.terminate()
        }
        try await shop.setSimulatedError(nil, forAPI: .purchase)
        shop.askToBuyEnabled = true
        await MainActor.run {
            openOffer()
            tap("Subscribe for")
            see("waiting for approval", "B2b Waiting for a parent")
            onScreen("waiting for approval")
        }
        shop.askToBuyEnabled = false
        shop.clearTransactions()
    }

    func testNoPrices() async throws {
        let shop = try freshStore()
        try await shop.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        await MainActor.run {
            start("together")
            tap("Settings")
            tap("Plus")
            see("Prices couldn’t load", "B3 No prices")
        }
        try await shop.setSimulatedError(nil, forAPI: .loadProducts)
        await MainActor.run {
            tap("Try again")
            see("Subscribe for $14.99")
        }
    }

    func testRestoringWithoutAPurchase() throws {
        // Without this the pretend App Store asks for a password first, as the real one may.
        try freshStore().disableDialogs = true
        openOffer()
        tapTop("Restore")
        skipSignIn()
        see("No Plus purchase was found", "B4 Nothing to restore")
        onScreen("No Plus purchase was found")
        tapTop("Privacy")
        see("Where your photos go")
        tapTop("Close")
        tap("See the newest frame and ideas")
        see("Newest", "B4b What is new, from the offer")
        tapTop("Close")
        tapTop("Close")
        // iOS ignores taps while the offer still slides away.
        gone("side by side")
        Thread.sleep(forTimeInterval: 1)
        tap("Restore purchase")
        skipSignIn()
        see("No Plus purchase was found")
        answer("OK")
        tap("New each month")
        see("Newest", "B5 What is new, from Settings")
        tap("See Plus")
        see("side by side")
    }

    /// Bought here: the plan can be managed here. Covered by the partner: it can't.
    func testPlusPages() throws {
        executionTimeAllowance = 300
        let shop = try freshStore()
        shop.disableDialogs = true
        addTeardownBlock { shop.clearTransactions() }
        openOffer()
        tap("Subscribe for")
        see("On for you")
        tap("Add the wide widget")
        see("Put it on your", "B6 How to add the wide widget")
        tap("Got it")
        tap("Done")
        see("Both of you", "B6b Settings after buying")
        tap("Restore purchase")
        see("Plus is on")
        answer("OK")
        tap("Stop sharing")
        see("Plus does not cancel itself", "B6c Stopping with a plan")
        tap("Cancel")
        app.terminate()
        shop.clearTransactions()
        start("plus")
        tap("Settings")
        see("Both of you", "B7 Settings with their Plus")
        let replay = app.switches["Replay old photos"].firstMatch
        let before = replay.value as? String
        replay.switches.firstMatch.tap()
        XCTAssertNotEqual(replay.value as? String, before)
        tap("Plus")
        see("it covers you too", "B7b Their Plus")
        tap("Done")
        tapTop("Close")
        tap("Settings")
        XCTAssertNotEqual(app.switches["Replay old photos"].firstMatch.value as? String, before, "the switch wasn’t remembered")
    }

    /// Apple's page to cancel the plan doesn't come, or iOS says that it can't show it. Then the same page opens in the browser.
    func testCancellingAlwaysOpensAPage() throws {
        executionTimeAllowance = 300
        let shop = try freshStore()
        shop.disableDialogs = true
        addTeardownBlock { shop.clearTransactions() }
        let browser = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        openOffer("together", ["-planPage", "stays"])
        tap("Subscribe for")
        see("On for you")
        tap("Done")
        see("Both of you")
        tap("Manage subscription")
        XCTAssertFalse(browser.wait(for: .runningForeground, timeout: 8), "the first press should wait for Apple’s page")
        tap("Manage subscription")
        XCTAssertTrue(browser.wait(for: .runningForeground, timeout: 60), "the second press opens the browser")
        browser.terminate()
        app.terminate()
        start("together", ["-planPage", "fails"])
        tap("Settings")
        see("Both of you")
        tap("Plus")
        see("On for you")
        tapTop("Manage subscription")
        XCTAssertTrue(browser.wait(for: .runningForeground, timeout: 60), "iOS can’t show the page, so the browser opens at once")
        browser.terminate()
    }

    /// Whoever has seen the offer doesn't get it by itself as well.
    func testTheOfferSeenInSettingsStaysAway() throws {
        _ = try freshStore()
        openOffer("answer")
        tapTop("Close")
        tapTop("Close")
        tap("Show Maya your day")
        tap("Take photo")
        tap("Send to Maya")
        XCTAssertFalse(app.buttons.matching(begins("Subscribe for")).firstMatch.waitForExistence(timeout: 13))
    }

    /// Someone who does something else right after sending isn't interrupted, not even after closing the camera later. The next photo brings it.
    func testOneOfferPerPhoto() throws {
        _ = try freshStore()
        let offer = app.buttons.matching(begins("Subscribe for")).firstMatch
        start("answer")
        let settings = app.buttons["Settings"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        // The offer comes after two seconds. Looking for the button again would take too long on a slow simulator.
        let place = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: settings.frame.midX, dy: settings.frame.midY))
        tap("Show Maya your day")
        tap("Take photo")
        tap("Send to Maya")
        Thread.sleep(forTimeInterval: 0.6)
        place.tap()
        see("Your name")
        tapTop("Close")
        tap("Show Maya your day")
        tap("Close")
        XCTAssertFalse(offer.waitForExistence(timeout: 13), "opened without a new photo")
        tap("Show Maya your day")
        tap("Take photo")
        tap("Send to Maya")
        XCTAssertTrue(offer.waitForExistence(timeout: 15), "the next photo should bring it")
    }

    // MARK: Photos

    /// A large photo is the full one, not the small copy for the widget.
    func testPhotosAreSharp() throws {
        start("together", ["-demoStripes", "YES"])
        app.buttons.matching(has("miss you")).firstMatch.tap()
        see("From Maya")
        Thread.sleep(forTimeInterval: 1)
        let picture = try XCTUnwrap(app.screenshot().image.cgImage)
        let part = try XCTUnwrap(picture.cropping(to: CGRect(x: picture.width / 3, y: picture.height * 2 / 5, width: 400, height: 1)))
        var dots = [UInt8](repeating: 0, count: 400)
        let page = try XCTUnwrap(CGContext(data: &dots, width: 400, height: 1, bitsPerComponent: 8, bytesPerRow: 400, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0))
        page.draw(part, in: CGRect(x: 0, y: 0, width: 400, height: 1))
        let change = zip(dots, dots.dropFirst()).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) } / 399
        XCTAssertGreaterThan(change, 65, "the lines are gone")
    }

    func testOneOlderPhoto() {
        start("together", ["-demoCount", "21"])
        tap("All photos")
        for _ in 0..<12 where !app.buttons["See Plus"].isHittable { app.swipeUp() }
        see("1 older photo", "P8 One older photo")
        tap("See Plus")
        see("side by side")
        tapTop("Close")
        see("1 older photo")
        app.terminate()
        // Exactly as many as are free.
        start("together", ["-demoCount", "20"])
        tap("All photos")
        for _ in 0..<8 { app.swipeUp(velocity: .fast) }
        XCTAssertFalse(app.buttons["See Plus"].exists)
    }

    func testPhotosInTheAlbum() {
        start("many")
        tap("All photos")
        // A wide photo is shown whole.
        tapPhoto(begins("Maya, "), 1)
        see("From Maya", "P9 A second photo")
        tapTop("Close")
        tapPhoto(begins("You, "))
        see("From you", "P9b One of ours")
        tapTop("Close")
        tap("Copy or delete all photos")
        see("Free, always")
        tapTop("Close")
        tap("Back")
        see("Show Maya your day")
    }

    func testCoveredPhotos() {
        start("covered")
        see("Show Maya your day", "P10 A covered photo on the main screen")
        tap("All photos")
        see("You and Maya", "P10b A covered photo in the album")
        tapPhoto(has("Covered photo"))
        see("This may be sensitive")
        tap("Keep it covered")
        gone("This may be sensitive")
        tap("Copy or delete all photos")
        see("Covered photos are left out")
    }

    func testNoPhotosLeft() {
        start("many")
        tap("Settings")
        tap("Copy or delete all photos")
        tap("Delete all photos")
        answer("Delete all photos")
        see("Send feedback", "P11 Settings without photos")
        tapTop("Close")
        see("Nothing here yet", "P11b Main without photos")
        tap("All photos")
        see("Photos you send and receive show up here", "P11c An empty album")
    }

    func testDeletingAfterItEnded() {
        start("ended")
        tap("See our photos")
        tapPhoto(has("Maya,"))
        see("From Maya")
        tap("Delete")
        see("It comes off this \(UIDevice.current.model)")
        answer("Delete")
        see("You and Maya", "P12 One photo less")
    }

    func testSavingToPhotos() {
        app.resetAuthorizationStatus(for: .photos)
        start("together")
        app.buttons.matching(has("miss you")).firstMatch.tap()
        tap("Save to Photos")
        see("iOS asks you next")
        answer("Continue")
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons
        let no = system.matching(NSPredicate(format: "label BEGINSWITH 'Don'")).firstMatch
        XCTAssertTrue(no.waitForExistence(timeout: 10), "iOS didn’t ask")
        no.tap()
        see("It couldn’t be saved")
        answer("OK")
        app.terminate()
        app.resetAuthorizationStatus(for: .photos)
        start("together")
        app.buttons.matching(has("miss you")).firstMatch.tap()
        tap("Save to Photos")
        answer("Continue")
        let yes = system.matching(NSPredicate(format: "label BEGINSWITH 'Allow' OR label == 'OK'")).firstMatch
        XCTAssertTrue(yes.waitForExistence(timeout: 10), "iOS didn’t ask")
        yes.tap()
        XCTAssertTrue(app.buttons["Saved"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["Saved"].isEnabled, "one copy is enough")
    }

    // MARK: Main screen

    /// Apple's own question, after the 10th photo sent and not before.
    func testTheRatingQuestion() {
        func asked() -> Bool {
            let words = NSPredicate(format: "label CONTAINS[c] 'enjoying' OR label CONTAINS[c] 'tap a star'")
            let places = [app!, XCUIApplication(bundleIdentifier: "com.apple.springboard")]
            for _ in 0..<8 {
                if places.contains(where: { $0.descendants(matching: .any).matching(words).firstMatch.exists }) { return true }
                Thread.sleep(forTimeInterval: 1)
            }
            return false
        }
        // Every second photo is ours, so 20 hold 10 of them. Only sending one brings the question, not closing the camera.
        start("together", ["-demoCount", "20", "-askedForRatingAt", "0"])
        tap("Show Maya your day")
        tap("Close")
        XCTAssertFalse(asked(), "asked after closing the camera")
        app.terminate()
        start("together", ["-demoCount", "18", "-askedForRatingAt", "0"])
        tap("Show Maya your day")
        tap("Close")
        XCTAssertFalse(asked(), "asked without a photo")
        tap("Show Maya your day")
        tap("Take photo")
        tap("Send to Maya")
        XCTAssertTrue(asked(), "didn’t ask after the 10th photo")
    }

    func testTheirSideOfTheScreen() {
        start("invited")
        type("Maya", into: "Your first name")
        tap("Join Leo")
        see("From Leo")
        tap("Later")
        see("Show Leo your day", "M1 The invited person’s main screen")
        tap("Settings")
        see("Your name", "M1b The invited person’s settings")
        tap("Your two faces")
        see("Only changes the drawing", "M1c The invited person’s faces")
    }

    // MARK: Settings

    func testTheNameToChange() {
        start("together")
        tap("Settings")
        tap("Your name")
        let field = app.alerts.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        XCTAssertEqual(field.value as? String, "Leo")
        answer("Cancel")
        XCTAssertTrue(app.buttons.matching(begins("Your name, Leo")).firstMatch.exists)
    }

    func testSettingsDetails() {
        executionTimeAllowance = 300
        start("many", ["-demoBlocked", "YES"])
        tap("Settings")
        see("Together since", "S1 Settings with a date")
        tap("Your two faces")
        app.segmentedControls.firstMatch.buttons["Woman"].tap()
        see("Only changes the drawing", "S2 Two women")
        app.segmentedControls.element(boundBy: 1).buttons["Man"].tap()
        see("Only changes the drawing", "S2b The other way around")
        tapTop("Close")
        see("Your two faces", "S2c Settings with other faces")
        tap("How to add the widget")
        see("Put it on your", "S3 How to add the widget")
        tap("Got it")
        tap("Send feedback")
        see("Email us")
        tapTop("Close")
        XCTAssertTrue(app.buttons.matching(begins("Blocked people, 1")).firstMatch.exists)
        tap("Blocked people")
        see("Unblocking doesn’t start sharing again", "S4 Blocked people")
        tap("Unblock")
        see("Nobody is blocked")
        tapTop("Close")
        gone("Blocked people")
        tap("Stop sharing")
        see("No more photos can be sent")
        tap("Cancel")
        tap("Block Maya")
        see("Sharing stops right away")
        app.buttons.matching(NSPredicate(format: "label == 'Block'")).firstMatch.tap()
        see("Far apart", "S5 After blocking")
    }

    func testSettingsWhileWaiting() {
        start("waiting")
        tap("Settings")
        see("Cancel the invite", "S6 Settings while waiting")
        tap("Cancel the invite")
        see("The link will stop working", "S6b Cancel the invite")
        tap("Keep it")
        gone("The link will stop working")
    }

    /// The first tap after opening counts, however early it comes.
    func testTheVeryFirstTap() {
        executionTimeAllowance = 600
        for round in 1...12 {
            start("new")
            tap("Take the first photo")
            if !app.buttons["Take photo"].waitForExistence(timeout: 6) {
                problems.append("round \(round): the first tap did nothing")
                tap("Take the first photo")
                problems.append(app.buttons["Take photo"].waitForExistence(timeout: 6) ? "the second tap worked" : "the second tap did nothing either")
            }
            app.terminate()
        }
    }
}
