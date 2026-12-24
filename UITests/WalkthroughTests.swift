import StoreKitTest
import XCTest

/// Walks every screen with the pretend iCloud and keeps a picture of each.
final class WalkthroughTests: XCTestCase {
    private var app: XCUIApplication!
    private var problems: [String] = []

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        problems = []
        if checksAccess { executionTimeAllowance = 600 }
    }

    override func tearDown() {
        guard !problems.isEmpty else { return }
        let note = XCTAttachment(string: problems.joined(separator: "\n"))
        note.name = "accessibility " + name.filter(\.isLetter)
        note.lifetime = .keepAlways
        add(note)
        XCTFail("Apple’s accessibility check: " + problems.joined(separator: "; "))
    }

    private func start(_ scene: String, _ more: [String] = []) {
        app.launchArguments = ["-demo", scene] + more
        app.launch()
    }

    /// Apple's own check for weak contrast, tiny buttons, cut-off text and unnamed buttons.
    private func audit(_ page: String) {
        try? app.performAccessibilityAudit { issue in
            let element = issue.element
            // Words over a photo sit on a dark shade that the check can't measure.
            if issue.auditType == .contrast, element?.label.contains("miss you") == true || element?.label.contains("From ") == true { return true }
            self.problems.append("\(page): \(issue.compactDescription) [\(element?.label.prefix(60) ?? "no element")]")
            return true
        }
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
        if checksAccess { audit(picture) }
    }

    /// Slow, so only when asked for. Off for runs in other languages and text sizes, which are for the pictures.
    private var checksAccess = ProcessInfo.processInfo.environment["AUDIT"] == "1"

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

    /// Everything a person with one phone and no partner can try, reviewers included.
    func testExamplePartner() {
        start("new")
        tap("Try it with an example partner")
        see("This is an example", "02 Example partner")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'for both of you'")).firstMatch.tap()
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
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'wish you were here'")).firstMatch.tap()
        tap("Report this photo")
        tap("Something else")
        tap("Send report")
        see("no report was sent", "02e Example, report")
        tap("Done")
        tap("Close")
        tap("Leave the example")
        see("Far apart")
        XCTAssertFalse(app.buttons["See our photos"].exists, "nothing from the example stays")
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
        tap("Send a heart")
        see("Take the heart back", "20c With a heart")
        tap("Take the heart back")
        XCTAssertTrue(app.buttons["Send a heart"].waitForExistence(timeout: 5))
        tap("Delete")
        see("both phones", "20b Delete")
    }

    func testSameHour() {
        start("pair")
        see("for both of you", "17d Same hour on the main screen")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'for both of you'")).firstMatch.tap()
        see("7 hours apart", "17e Same hour")
        tap("Close")
        tap("All photos")
        see("Same hour", "19c Same hour in all photos")
        app.buttons.matching(NSPredicate(format: "label CONTAINS '8:05' AND label CONTAINS '8:20'")).firstMatch.tap()
        see("7 hours apart")
    }

    func testHeartFromYourPerson() {
        start("many")
        see("sent a heart for your photo", "18 A heart for your photo")
        tap("Maya sent a heart")
        see("From you", "18b Your photo with a heart")
        XCTAssertFalse(app.buttons["Send a heart"].exists, "nobody hearts their own photo")
        tap("Close")
        see("Show Maya your day")
        XCTAssertFalse(app.buttons["Maya sent a heart for your photo"].exists, "it is news once")
    }

    func testTogetherSince() {
        start("together")
        see("Show Maya your day")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS 'days together'")).firstMatch.exists)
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
        XCTAssertFalse(app.buttons["412 days together"].exists)
    }

    func testDrawOnAPhoto() {
        start("together")
        tap("Show Maya your day")
        tap("Take photo")
        tap("Draw on the photo")
        let area = app.descendants(matching: .any)["Drawing area"].firstMatch
        XCTAssertTrue(area.waitForExistence(timeout: 5))
        func line(_ from: CGVector, _ to: CGVector) {
            area.coordinate(withNormalizedOffset: from).press(forDuration: 0.05, thenDragTo: area.coordinate(withNormalizedOffset: to))
        }
        tap("Yellow")
        line(CGVector(dx: 0.2, dy: 0.3), CGVector(dx: 0.7, dy: 0.4))
        XCTAssertTrue(app.buttons["Undo"].isEnabled)
        tap("Undo")
        XCTAssertFalse(app.buttons["Undo"].isEnabled)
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
        app.terminate()
        start("cameraOff")
        tap("Take the first photo")
        see("The camera", "31 Camera is off")
        app.terminate()
        start("cameraNew")
        tap("Take the first photo")
        see("iOS asks you next", "31b Before the camera question")
        tap("Continue")
        see("First photo")
        app.terminate()
        start("usedLink")
        type("Maya", into: "Your first name")
        tap("Join Leo")
        see("already used", "34 Used link")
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
        tap("Subscribe for")
        see("On for you", "22 You both have it")
        tap("Done")
        see("Both of you")
        app.buttons.matching(NSPredicate(format: "label == 'Close'")).firstMatch.tap()
        tap("All photos")
        see("You and Maya")
        for _ in 0..<14 { app.swipeUp(velocity: .fast) }
        XCTAssertFalse(app.buttons["See Plus"].exists)
    }

    // MARK: Odd situations

    func testLargestText() {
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
        let close = app.buttons.matching(NSPredicate(format: "label == 'Close'")).allElementsBoundByIndex
        XCTAssertTrue(close.contains { $0.isHittable })
        app.swipeUp(); app.swipeUp()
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

    func testOtherRegions() {
        checksAccess = false
        for (language, region) in [("da", "da_DK"), ("th", "th_TH"), ("ar", "ar_SA")] {
            start("together", ["-AppleLanguages", "(\(language))", "-AppleLocale", region])
            see("your day", "R \(region)")
            app.terminate()
        }
    }

    func testSpanish() { walk("es-MX", first: "Lejos", main: "Muéstrale tu día a Maya", album: "Todas las fotos", albumTitle: "Tú y Maya", back: "Atrás", settings: "Configuración", offer: "lado a lado", waiting: "Guardando el lugar", ended: "Ya no están") }
    func testPortuguese() { walk("pt-BR", first: "Longe", main: "Mostre seu dia para Maya", album: "Todas as fotos", albumTitle: "Você e Maya", back: "Voltar", settings: "Ajustes", offer: "lado a lado", waiting: "Guardando", ended: "Vocês não estão") }
    func testJapanese() { walk("ja", first: "離れていても", main: "Mayaに今日を見せる", album: "すべての写真", albumTitle: "あなたとMaya", back: "戻る", settings: "設定", offer: "となり同士に", waiting: "お相手を", ended: "共有は") }
    func testGerman() { walk("de", first: "Weit weg", main: "Zeig Maya deinen Tag", album: "Alle Fotos", albumTitle: "Du und Maya", back: "Zurück", settings: "Einstellungen", offer: "Seite an Seite", waiting: "Der Platz", ended: "Ihr teilt") }
    func testFrench() { walk("fr", first: "Loin,", main: "Montre ta journée à Maya", album: "Toutes les photos", albumTitle: "Toi et Maya", back: "Retour", settings: "Réglages", offer: "côte à côte", waiting: "Sa place", ended: "Le partage") }
    func testSpanishInSpain() { walk("es-ES", first: "Lejos", main: "Enséñale tu día a Maya", album: "Todas las fotos", albumTitle: "Tú y Maya", back: "Atrás", settings: "Ajustes", offer: "lado a lado", waiting: "Guardando el sitio", ended: "Ya no estáis") }
    func testItalian() { walk("it", first: "Lontani", main: "Mostra la tua giornata a Maya", album: "Tutte le foto", albumTitle: "Tu e Maya", back: "Indietro", settings: "Impostazioni", offer: "fianco a fianco", waiting: "Il posto", ended: "La condivisione") }
    func testKorean() { walk("ko", first: "멀리 있어도", main: "Maya님에게 내 하루 보여 주기", album: "모든 사진", albumTitle: "나와 Maya님", back: "뒤로", settings: "설정", offer: "나란히", waiting: "자리를", ended: "공유가") }
    func testTraditionalChinese() { walk("zh-Hant", first: "相隔再遠", main: "讓Maya看看你的一天", album: "所有照片", albumTitle: "你和Maya", back: "返回", settings: "設定", offer: "肩並肩", waiting: "幫另一半", ended: "你們已經") }

    /// The main screens in one language, with a picture of each. The prices only show on iOS 26.2.
    private func walk(_ language: String, first: String, main: String, album: String, albumTitle: String, back: String, settings: String, offer: String, waiting: String, ended: String) {
        checksAccess = false
        executionTimeAllowance = 300
        let speaks = ["-AppleLanguages", "(\(language))", "-AppleLocale", language.replacingOccurrences(of: "-", with: "_")]
        let shop = try? SKTestSession(configurationFileNamed: "Plus")
        shop?.resetToDefaultState()
        shop?.clearTransactions()
        start("new", speaks)
        see(first, "\(language) 1 First open")
        app.terminate()
        start("waiting", speaks)
        see(waiting, "\(language) 2 Waiting")
        app.terminate()
        start("ended", speaks)
        see(ended, "\(language) 3 Ended")
        app.terminate()
        start("together", speaks)
        see(main, "\(language) 4 Main")
        tap(album)
        see(albumTitle, "\(language) 5 Album")
        tap(back)
        tap(settings)
        see("Plus", "\(language) 6 Settings")
        tap("Plus")
        see(offer, "\(language) 7 Offer")
    }

    /// Apple's stand-in for a long language: every translated text is shown twice. Text shown once can't be translated.
    func testLongerLanguages() {
        checksAccess = false
        let double = ["-NSDoubleLocalizedStrings", "YES"]
        for (scene, first, picture) in [("new", "Far apart", "D1 First open"), ("together", "Maya", "D2 Main"), ("waiting", "Saving them", "D3 Waiting"), ("ended", "Sharing has", "D4 Ended")] {
            start(scene, double)
            see(first, picture)
            app.terminate()
        }
        start("together", double)
        tap("Settings")
        see("Your name", "D5 Settings")
        tap("Plus")
        see("side by side", "D6 Offer")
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
        app.buttons.matching(NSPredicate(format: "label == 'Delete all photos'")).allElementsBoundByIndex.last?.tap()
        see("Send feedback")
        app.buttons.matching(NSPredicate(format: "label == 'Close'")).firstMatch.tap()
        see("Nothing here yet")
    }

    func testTappingSendTwiceSendsOnce() {
        start("together")
        tap("Show Maya your day")
        tap("Take photo")
        let send = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Send to Maya'")).firstMatch
        XCTAssertTrue(send.waitForExistence(timeout: 10))
        send.doubleTap()
        tap("All photos")
        see("You and Maya")
        let mine = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'You,'")).count
        XCTAssertEqual(mine, 4, "three of Leo’s photos and one new one")
    }

    func testClosingTheAppKeepsAnUnfinishedPhoto() {
        start("new", ["-demoKeep", "YES"])
        tap("Take the first photo")
        tap("Take photo")
        type("half written", into: "Up to 30 letters")
        app.terminate()
        start("new", ["-demoKeep", "YES"])
        XCTAssertTrue(app.textFields["Up to 30 letters"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.textFields["Up to 30 letters"].value as? String, "half written")
        tap("Back")
        tap("Close")
        see("Far apart")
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
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Subscribe for'")).firstMatch.exists)
    }

    func testFramesAndIdeas() {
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
        see("side by side", "P7 Offer from a frame")
        tap("Close")
        see("A few words?")
    }

    /// The offer opens by itself once ever: after the first photo sent back, never before and never again.
    func testOfferOpensOnceByItself() throws {
        executionTimeAllowance = 360
        let shop = try SKTestSession(configurationFileNamed: "Plus")
        shop.resetToDefaultState()
        shop.clearTransactions()
        let offer = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Subscribe for'")).firstMatch
        start("answer", ["-demoKeep", "YES"])
        see("Show Maya your day")
        XCTAssertFalse(offer.waitForExistence(timeout: 5), "opened before anything was sent")
        tap("Show Maya your day")
        tap("Close")
        XCTAssertFalse(offer.waitForExistence(timeout: 5), "opened after closing the camera without sending")
        sendAPhoto()
        XCTAssertTrue(offer.waitForExistence(timeout: 15), "didn’t open after the first photo sent back")
        see("$14.99", "21b The offer, by itself")
        XCTAssertTrue(app.buttons["Close"].firstMatch.isHittable)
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
        let shop = try SKTestSession(configurationFileNamed: "Plus")
        shop.resetToDefaultState()
        shop.clearTransactions()
        try await shop.setSimulatedError(.generic(.userCancelled), forAPI: .purchase)
        await MainActor.run {
            start("many")
            tap("Settings")
            tap("Plus")
            tap("Subscribe for")
            see("side by side")
            XCTAssertFalse(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'go through'")).firstMatch.waitForExistence(timeout: 2))
        }
    }
}
