import XCTest
@testable import Sill

/// Notes what the app asks of iCloud. Nothing leaves the simulator.
private final class NotingCloud: Cloud, PhotoChecker, @unchecked Sendable {
    let isOn = false
    private let lock = NSLock()
    private var notes: [String] = []
    private var people: [Person] = []
    var problem: CloudProblem?
    var status = CloudAccount.ready
    var found: Couple?
    var blocked: [BlockedPerson] = []
    var barred = false

    var asked: [String] { lock.withLock { notes } }
    var saved: [Person] { lock.withLock { people } }
    private func note(_ text: String) throws {
        if let problem { throw problem }
        lock.withLock { notes.append(text) }
    }

    func isSensitive(_ file: URL) async throws -> Bool { false }
    func account() async -> CloudAccount { status }
    func createSpace(me: Person) async throws -> NewSpace { try note("create \(me.name)"); return NewSpace(space: "new", spaceOwner: "me", inviteURL: URL(string: "https://link/1")!) }
    func newLink(for couple: Couple) async throws -> URL { try note("link"); return URL(string: "https://link/2")! }
    func join(_ invitation: Invitation, me: Person) async throws -> SpaceToClose { try note("join \(me.name)"); return SpaceToClose(space: "theirs", spaceOwner: "leo", side: .guest) }
    func existingCouple() async throws -> Couple? { found }
    func save(_ person: Person, in couple: Couple, tellPartner: Bool) async throws { try note("save"); lock.withLock { people.append(person) } }
    func send(_ photo: Photo, file: URL, in couple: Couple) async throws { try note("send \(photo.words) in \(couple.space)") }
    func remove(_ ids: [String], in couple: Couple) async throws { try note("remove \(ids.sorted().joined(separator: " "))") }
    func clear(_ ids: [String], in couple: Couple) async throws { try note("clear") }
    func sendHeart(_ photo: String, at date: Date?, in couple: Couple) async throws { try note("heart \(photo) \(date != nil)") }
    func saveSince(_ day: String?, in couple: Couple) async throws { try note("since \(day ?? "none")") }
    func changes(in couple: Couple, since bookmark: Data?) async throws -> CloudChanges { if let problem { throw problem }; return CloudChanges() }
    func close(_ space: SpaceToClose) async throws { try note("close \(space.space)") }
    func subscribe(as side: Side) async throws { try note("subscribe \(side.rawValue)") }
    func report(_ report: PhotoReport) async throws { try note("report \(report.reason) \(report.words) \(report.senderID ?? "")") }
    func isBarred() async throws -> Bool { barred }
    func saveBlockList(_ people: [BlockedPerson]) async throws { try note("block list \(people.map(\.name).joined())") }
    func blockList() async throws -> [BlockedPerson] { blocked }
}

/// Every action in the app, and what the other phone gets to hear of it.
@MainActor
final class AppModelTests: XCTestCase {
    private var cloud: NotingCloud!
    private var store: Store!

    override func setUp() async throws {
        cloud = NotingCloud()
        store = Store(folder: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString))
        UserDefaults.standard.removeObject(forKey: "barCheckedOn")
    }

    override func tearDown() async throws { UserDefaults.standard.removeObject(forKey: "barCheckedOn") }

    private func model(_ edit: (inout AppState) -> Void = { _ in }) throws -> AppModel {
        try store.update(edit)
        return AppModel(store: store, cloud: cloud, checker: cloud)
    }

    private func couple(_ stage: Couple.Stage = .together, side: Side = .host) -> Couple {
        Couple(space: "s", spaceOwner: "me", side: side, stage: stage, me: Person(name: "Leo", zone: TimeZone.current.identifier),
               partner: Person(name: "Maya", zone: "Europe/Madrid"), partnerID: "maya-id", inviteURL: URL(string: "https://link/0"))
    }

    private func photo(_ id: String, mine: Bool = false) -> Photo {
        try? Data([1]).write(to: store.photoFile(id))
        return Photo(id: id, space: "s", fromMe: mine, name: mine ? "Leo" : "Maya", words: "hi", sentAt: .now.addingTimeInterval(-600), zone: "Europe/Madrid")
    }

    private var picture: Data { get throws { try XCTUnwrap(DemoCloud.picture("harbor")) } }

    /// Waits until iCloud has heard it.
    private func hears(_ text: String, file: StaticString = #filePath, line: UInt = #line) async throws {
        for _ in 0..<100 where !cloud.asked.contains(text) { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertTrue(cloud.asked.contains(text), "“\(text)” is not in \(cloud.asked)", file: file, line: line)
    }

    func testANewNameReachesThePartner() async throws {
        let model = try model { $0.couple = self.couple() }
        model.rename("  Leonard ")
        XCTAssertEqual(model.state.couple?.me.name, "Leonard")
        try await hears("save")
        XCTAssertEqual(cloud.saved.last?.name, "Leonard")
    }

    func testAnotherTimeZoneReachesThePartner() async throws {
        let model = try model { $0.couple = self.couple(); $0.couple?.me.zone = "Asia/Tokyo" }
        await model.refresh()
        try await hears("save")
        XCTAssertEqual(cloud.saved.last?.zone, TimeZone.current.identifier)
    }

    func testStartingAndANewLink() async throws {
        let model = try model()
        await model.startFirstPhoto()
        XCTAssertEqual(model.sheet, .compose)
        let worked = await model.createSpace(name: "Leo", picture: try picture, words: "hi from here")
        XCTAssertTrue(worked)
        XCTAssertEqual(model.state.couple?.stage, .inviting)
        XCTAssertFalse(model.inviteWasShown)
        XCTAssertTrue(model.inviteMessage.contains("https://link/1"))
        XCTAssertTrue(model.hasJustSent)
        try await hears("send hi from here in new")
        try await hears("subscribe host")
        await model.newInviteLink()
        XCTAssertTrue(model.inviteMessage.contains("https://link/2"))
        XCTAssertFalse(model.isBusy)
    }

    func testNoAccountOpensNothing() async throws {
        let model = try model()
        cloud.status = .signedOut
        await model.startFirstPhoto()
        XCTAssertNil(model.sheet)
        XCTAssertEqual(model.trouble, .noAccount)
        cloud.status = .unavailable
        await model.startFirstPhoto()
        XCTAssertNil(model.sheet)
        guard case .failed = model.trouble else { return XCTFail("nothing said") }
    }

    func testJoining() async throws {
        let model = try model()
        let invite = Invitation(id: "theirs", from: "Leo", fromID: "leo-id")
        model.receive(invite, isMine: false)
        XCTAssertEqual(model.invitation?.id, "theirs")
        await model.join(invite, name: "Maya")
        XCTAssertNil(model.invitation)
        XCTAssertEqual(model.state.couple?.partnerID, "leo-id")
        try await hears("join Maya")
        try await hears("subscribe guest")
    }

    func testInvitesThatDoNotFit() throws {
        let model = try model { $0.couple = self.couple(); $0.blocked = [BlockedPerson(id: "x", name: "Ex", date: .now)] }
        func trouble(_ id: String, from: String?, isMine: Bool = false) -> AppModel.Trouble? {
            model.trouble = nil
            model.receive(Invitation(id: id, from: "", fromID: from), isMine: isMine)
            XCTAssertNil(model.invitation)
            return model.trouble
        }
        XCTAssertEqual(trouble("s", from: nil, isMine: true), .ownLink)
        XCTAssertEqual(trouble("other", from: "x"), .blockedPerson(model.state.blocked[0]))
        XCTAssertEqual(trouble("other", from: "new"), .alreadySharing)
        XCTAssertNil(trouble("s", from: "maya-id"))
    }

    func testAUsedLink() async throws {
        let model = try model()
        let invite = Invitation(id: "theirs", from: "Leo", fromID: "leo-id")
        for (problem, stays) in [(CloudProblem.linkUsed, false), (.offline, true), (.storageFull, true)] {
            model.receive(invite, isMine: false)
            cloud.problem = problem
            await model.join(invite, name: "Maya")
            XCTAssertEqual(model.invitation != nil, stays, "\(problem)")
            XCTAssertNotNil(model.trouble)
            XCTAssertNil(model.state.couple)
        }
    }

    func testSendingHeartsDatesAndDeleting() async throws {
        let model = try model { $0.couple = self.couple(); $0.photos = [self.photo("a"), self.photo("b", mine: true), self.photo("c")] }
        XCTAssertTrue(model.send(try picture, words: String(repeating: "x", count: 40), frame: "firstLight"))
        XCTAssertEqual(model.state.latestFromMe?.words.count, Limits.words)
        XCTAssertNil(model.state.latestFromMe?.frame, "a frame needs Plus")
        model.toggleHeart(model.state.photos[0])
        try await hears("heart a true")
        model.setSince("2024-02-14")
        try await hears("since 2024-02-14")
        model.delete(model.state.photos[0])
        try await hears("remove a")
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.photoFile("a").path(percentEncoded: false)))
        model.deleteAllPhotos()
        XCTAssertTrue(model.state.photos.isEmpty)
        for _ in 0..<100 where !cloud.asked.contains(where: { $0.hasPrefix("remove") && $0.contains("b") && $0.contains("c") }) { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertTrue(cloud.asked.contains { $0.hasPrefix("remove") && $0.contains("b") && $0.contains("c") }, "\(cloud.asked)")
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.photoFile("c").path(percentEncoded: false)))
    }

    func testAFrameWithPlus() throws {
        let model = try model { $0.couple = self.couple(); $0.couple?.partner?.plusUntil = .now.addingTimeInterval(3600) }
        XCTAssertTrue(model.hasPlus)
        XCTAssertTrue(model.send(try picture, words: "", frame: "firstLight"))
        XCTAssertEqual(model.state.latestFromMe?.frame, "firstLight")
        XCTAssertFalse(model.send(Data([1, 2]), words: ""), "not a picture")
        XCTAssertNotNil(model.trouble)
    }

    func testReportingAndBlocking() async throws {
        let model = try model { $0.couple = self.couple(); $0.photos = [self.photo("a")] }
        let plain = await model.report(model.state.photos[0], reason: "bullying", alsoBlock: false)
        XCTAssertTrue(plain)
        XCTAssertNotNil(model.state.couple)
        try await hears("report bullying hi maya-id")
        let both = await model.report(model.state.photos[0], reason: "other", alsoBlock: true)
        XCTAssertTrue(both)
        XCTAssertNil(model.state.couple)
        try await hears("close s")
        try await hears("block list Maya")
        model.unblock(model.state.blocked[0])
        XCTAssertTrue(model.state.blocked.isEmpty)
        try await hears("block list ")
        cloud.problem = .offline
        let failed = await model.report(photo("a"), reason: "other", alsoBlock: true)
        XCTAssertFalse(failed)
        XCTAssertNotNil(model.trouble)
    }

    func testStopping() async throws {
        let model = try model { $0.couple = self.couple(); $0.photos = [self.photo("a")] }
        model.sheet = .settings
        model.stopSharing()
        XCTAssertNil(model.state.couple)
        XCTAssertNil(model.sheet)
        XCTAssertEqual(model.state.photos.count, 1, "photos stay")
        try await hears("close s")
    }

    func testANewPhoneFindsTheCoupleAgain() async throws {
        cloud.found = couple(side: .guest)
        cloud.blocked = [BlockedPerson(id: "x", name: "Ex", date: .now)]
        let model = try model()
        await model.refresh()
        XCTAssertEqual(model.state.couple?.space, "s")
        XCTAssertEqual(model.state.blocked.map(\.id), ["x"])
        XCTAssertTrue(model.inviteWasShown)
        try await hears("subscribe guest")
    }

    func testWhatGoesWrongIsSaid() async throws {
        let model = try model { $0.couple = self.couple() }
        cloud.problem = .offline
        await model.refresh()
        XCTAssertTrue(model.isOffline)
        XCTAssertNil(model.trouble, "no signal is no reason for a question on the screen")
        cloud.problem = .signedOut
        await model.refresh()
        XCTAssertFalse(model.isOffline)
        XCTAssertEqual(model.trouble, .noAccount)
        // The photos count toward the storage of whoever sent the invite.
        cloud.problem = .storageFull
        await model.refresh()
        XCTAssertEqual(model.trouble, .failed("Your iCloud storage is full, so photos can’t be sent. You can make room in the Settings app."))
        let guest = try self.model { $0.couple?.side = .guest }
        await guest.refresh()
        XCTAssertEqual(guest.trouble, .failed("Maya’s iCloud storage is full, so photos can’t be sent. They wait on this phone and send themselves once there is room."))
    }

    func testAClosedAccount() async throws {
        cloud.barred = true
        let model = try model { $0.couple = self.couple() }
        await model.refresh()
        XCTAssertTrue(model.state.isBarred)
        cloud.barred = false
        await model.refresh()
        XCTAssertFalse(model.state.isBarred, "asked again at once, not tomorrow")
    }

    func testLinksFromTheWidget() throws {
        let model = try model { $0.couple = self.couple() }
        model.open(try XCTUnwrap(URL(string: "sill://camera")))
        XCTAssertEqual(model.sheet, .compose)
        model.open(try XCTUnwrap(URL(string: "sill://home")))
        XCTAssertNil(model.sheet)
        model.open(try XCTUnwrap(URL(string: "https://camera")))
        XCTAssertNil(model.sheet)
    }

    func testSwitchesAreRemembered() throws {
        let model = try model { $0.couple = self.couple(); $0.photos = [self.photo("a")]; $0.photos[0].check = .covered; $0.photos[0].heartIsNew = true }
        model.setReplay(false)
        model.setFaces(Faces(me: .woman, partner: .woman))
        model.finishWidgetGuide()
        model.offerWasSeen()
        model.uncover(model.state.photos[0])
        model.heartsWereSeen()
        let saved = store.read()
        XCTAssertFalse(saved.replay)
        XCTAssertEqual(saved.faces, Faces(me: .woman, partner: .woman))
        XCTAssertTrue(saved.hasSeenWidgetGuide)
        XCTAssertTrue(saved.hasSeenOffer)
        XCTAssertEqual(saved.photos[0].check, .uncovered)
        XCTAssertNotEqual(saved.photos[0].heartIsNew, true)
    }

    func testNamesAndSides() throws {
        var state = AppState(couple: couple())
        XCTAssertEqual(state.partnerName, "Maya")
        XCTAssertFalse(state.partnerIsLeft)
        let words = TimeWords(now: Date(timeIntervalSince1970: 1_798_126_860), here: try XCTUnwrap(TimeZone(identifier: "America/Chicago")))
        // 9:41 AM in Chicago, 4:41 PM in Madrid.
        XCTAssertTrue(state.halves(at: words).left.isDay)
        XCTAssertEqual(state.halves(at: words).left.face, .man)
        state.couple?.partner?.zone = "Asia/Tokyo"
        XCTAssertFalse(state.halves(at: words).right.isDay)
        state.couple?.side = .guest
        XCTAssertTrue(state.partnerIsLeft)
        XCTAssertFalse(state.halves(at: words).left.isDay)
        XCTAssertFalse(state.halves(at: words).left.isMissing)
        state.couple?.partner = nil
        XCTAssertTrue(state.halves(at: words).left.isMissing)
        XCTAssertEqual(state.partnerName, "Your person")
        XCTAssertEqual(state.partnerInline, "your person")
    }
}
