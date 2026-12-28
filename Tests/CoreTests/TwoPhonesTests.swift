import XCTest
@testable import SillCore

/// One pretend iCloud space that two phones share, with the same rules as the real one.
actor PretendSpace {
    enum Item { case person(Side, Person), photo(ArrivedPhoto), removed(String), heart(ArrivedHeart), since(ArrivedSince) }
    private(set) var log: [Item] = []
    private(set) var photos: [String: ArrivedPhoto] = [:]
    var exists = true
    var isOffline = false
    var hasGuest = false
    var guestID = "maya-id"
    var closed = 0

    func set(offline: Bool) { isOffline = offline }
    func join(as id: String) { hasGuest = true; guestID = id }
    func check() throws {
        if isOffline { throw CloudProblem.offline }
        if !exists { throw CloudProblem.spaceGone }
    }
    func write(_ item: Item) throws {
        try check()
        log.append(item)
        if case .photo(let photo) = item { photos[photo.id] = photo }
    }
    func delete(_ ids: [String]) throws { try check(); ids.forEach { photos[$0] = nil } }
    func close(_ side: Side) throws {
        if isOffline { throw CloudProblem.offline }
        closed += 1
        if side == .host { exists = false } else { hasGuest = false }
    }
    func read(from start: Int, side: Side) throws -> CloudChanges {
        if isOffline { throw CloudProblem.offline }
        var changes = CloudChanges()
        guard exists, side == .host || hasGuest else { changes.spaceIsGone = true; return changes }
        for item in log.dropFirst(start) {
            switch item {
            case .person(let side, let person): changes.people[side] = person
            case .photo(let photo): if photos[photo.id] != nil { changes.photos.append(photo) }
            case .removed(let id): changes.removed.append(id)
            case .heart(let heart): changes.hearts.append(heart)
            case .since(let since): changes.since = since
            }
        }
        changes.partnerID = side == .host ? (hasGuest ? guestID : nil) : "leo-id"
        changes.partnerIsGone = side == .host && !hasGuest
        changes.bookmark = Data(String(log.count).utf8)
        return changes
    }
}

struct PretendCloud: Cloud {
    let space: PretendSpace
    /// Something that happens on the phone while iCloud is busy with a photo ("send") or a look ("changes").
    var meanwhile: @Sendable (String) async throws -> Void = { _ in }

    func account() async -> CloudAccount { .ready }
    func createSpace(me: Person) async throws -> NewSpace { NewSpace(space: "s", spaceOwner: "leo", inviteURL: URL(string: "https://x")!) }
    func newLink(for couple: Couple) async throws -> URL { URL(string: "https://y")! }
    func join(_ invitation: Invitation, me: Person) async throws -> SpaceToClose { SpaceToClose(space: "s", spaceOwner: "leo", side: .guest) }
    func existingCouple() async throws -> Couple? { nil }
    func save(_ person: Person, in couple: Couple, tellPartner: Bool) async throws {
        XCTAssertFalse(tellPartner, "a new name or time zone is no reason for an alert")
        try await space.write(.person(couple.side, person))
    }
    func send(_ photo: Photo, file: URL, in couple: Couple) async throws {
        try await space.write(.photo(ArrivedPhoto(id: photo.id, side: couple.side, words: photo.words, sentAt: photo.sentAt, zone: photo.zone, file: file, frame: photo.frame)))
        try await meanwhile("send")
    }
    func remove(_ ids: [String], in couple: Couple) async throws {
        for id in ids { try await space.write(.removed(id)) }
        try await space.delete(ids)
    }
    func sendHeart(_ photo: String, at date: Date?, in couple: Couple) async throws { try await space.write(.heart(ArrivedHeart(photo: photo, side: couple.side, at: date))) }
    func saveSince(_ day: String?, in couple: Couple) async throws { try await space.write(.since(ArrivedSince(day: day))) }
    func clear(_ ids: [String], in couple: Couple) async throws { try await space.delete(ids) }
    func changes(in couple: Couple, since bookmark: Data?) async throws -> CloudChanges {
        try await meanwhile("changes")
        return try await space.read(from: bookmark.flatMap { Int(String(decoding: $0, as: UTF8.self)) } ?? 0, side: couple.side)
    }
    func close(_ old: SpaceToClose) async throws { try await space.close(old.side) }
    func subscribe(as side: Side) async throws {}
    func report(_ report: PhotoReport) async throws {}
    func isBarred() async throws -> Bool { false }
    func saveBlockList(_ people: [BlockedPerson]) async throws {}
    func blockList() async throws -> [BlockedPerson] { [] }
}

struct PretendChecker: PhotoChecker {
    var isOn = false
    var flags = false
    var fails = false
    func isSensitive(_ file: URL) async throws -> Bool {
        if fails { throw CloudProblem.other("no answer") }
        return flags
    }
}

struct Phone {
    let store: Store
    let engine: Engine
    let widget: Engine

    init(_ side: Side, _ space: PretendSpace, checker: PretendChecker = PretendChecker()) throws {
        store = Store(folder: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let cloud = PretendCloud(space: space)
        engine = Engine(store: store, cloud: cloud, checker: checker) { try? Data(contentsOf: $0) }
        widget = Engine(store: store, cloud: cloud, checker: checker, caller: .widget) { try? Data(contentsOf: $0) }
        let me = Person(name: side == .host ? "Leo" : "Maya", zone: "GMT")
        try store.update {
            $0.couple = Couple(space: "s", spaceOwner: "leo", side: side, stage: side == .host ? .inviting : .together, me: me)
            $0.personNeedsSaving = true
        }
    }

    @discardableResult
    func add(_ words: String, minutesAgo: Double = 0) throws -> String {
        let id = UUID().uuidString
        try Data(words.utf8).write(to: store.photoFile(id))
        try store.update {
            $0.photos.append(Photo(id: id, space: "s", fromMe: true, name: "", words: words, sentAt: Date().addingTimeInterval(-minutesAgo * 60), zone: "GMT", delivered: false, frame: "stamp"))
        }
        return id
    }

    var words: [String] { store.read().album.map(\.words) }
    func hasFile(_ id: String) -> Bool { FileManager.default.fileExists(atPath: store.photoFile(id).path) }
}

final class TwoPhonesTests: XCTestCase {
    private func pair(checker: PretendChecker = PretendChecker()) async throws -> (PretendSpace, Phone, Phone) {
        let space = PretendSpace()
        let leo = try Phone(.host, space), maya = try Phone(.guest, space, checker: checker)
        try leo.add("first", minutesAgo: 60)
        _ = await leo.engine.sync()
        await space.join(as: "maya-id")
        _ = await maya.engine.sync()
        return (space, leo, maya)
    }

    func testInviteJoinAndAnswer() async throws {
        let (_, leo, maya) = try await pair()
        XCTAssertEqual(maya.words, ["first"])
        XCTAssertEqual(maya.store.read().photos[0].frame, "stamp", "the frame arrives with the photo")
        let joined = await leo.engine.sync()
        XCTAssertTrue(joined.partnerJoined)
        XCTAssertEqual(leo.store.read().couple?.stage, .together)
        let answer = try maya.add("miss you")
        _ = await maya.engine.sync()
        let report = await leo.engine.sync()
        XCTAssertEqual(report.newPhotos, 1)
        XCTAssertTrue(leo.hasFile(answer))
        XCTAssertEqual(leo.store.read().widgetPlan(from: Date())[0].theirs?.words, "miss you")
    }

    func testAHeartArrivesOnceAndCanBeTakenBack() async throws {
        let (space, leo, maya) = try await pair()
        _ = await leo.engine.sync()
        let id = leo.store.read().photos[0].id
        try leo.store.update { $0.toggleHeart(id, at: Date()) }
        XCTAssertNil(leo.store.read().photos[0].heartedAt, "nobody hearts their own photo")
        // Without a signal it waits, and says so.
        await space.set(offline: true)
        try maya.store.update { $0.toggleHeart(id, at: Date()) }
        _ = await maya.engine.sync()
        XCTAssertEqual(maya.store.read().heartsToSend.map(\.id), [id])
        _ = await leo.engine.sync()
        XCTAssertNil(leo.store.read().newHeart)
        await space.set(offline: false)
        _ = await maya.engine.sync()
        XCTAssertTrue(maya.store.read().heartsToSend.isEmpty)
        XCTAssertNil(leo.store.read().newHeart, "it hasn’t been fetched yet")
        _ = await leo.engine.sync()
        XCTAssertEqual(leo.store.read().newHeart?.id, id)
        try leo.store.update { $0.heartsWereSeen() }
        XCTAssertNil(leo.store.read().newHeart)
        XCTAssertNotNil(leo.store.read().photos[0].heartedAt, "the heart stays on the photo")
        try maya.store.update { $0.toggleHeart(id, at: Date()) }
        _ = await maya.engine.sync()
        _ = await leo.engine.sync()
        XCTAssertNil(leo.store.read().photos[0].heartedAt)
        XCTAssertNil(leo.store.read().newHeart)
    }

    func testHeartsOnANewPhoneAreNotNews() async throws {
        let (_, leo, maya) = try await pair()
        try maya.store.update { state in state.toggleHeart(state.photos[0].id, at: Date()) }
        _ = await maya.engine.sync()
        _ = await leo.engine.sync()
        // A second device of Leo's starts empty.
        try leo.store.update { $0.photos = []; $0.bookmark = nil }
        _ = await leo.engine.sync()
        XCTAssertNotNil(leo.store.read().photos[0].heartedAt)
        XCTAssertNil(leo.store.read().newHeart)
    }

    func testAWrongHeartIsIgnored() async throws {
        let (space, leo, maya) = try await pair()
        let id = leo.store.read().photos[0].id
        try await space.write(.heart(ArrivedHeart(photo: id, side: .host, at: Date())))
        try await space.write(.heart(ArrivedHeart(photo: "nobody knows", side: .guest, at: Date())))
        _ = await leo.engine.sync()
        _ = await maya.engine.sync()
        XCTAssertNil(leo.store.read().photos[0].heartedAt)
        XCTAssertNil(maya.store.read().photos[0].heartedAt)
        try maya.store.update { $0.photos[0].check = .covered; $0.toggleHeart(id, at: Date()) }
        XCTAssertNil(maya.store.read().photos[0].heartedAt, "a covered photo has to be seen first")
    }

    func testEitherPersonCanSetChangeAndRemoveTheDate() async throws {
        let (space, leo, maya) = try await pair()
        func since(_ phone: Phone) -> String? { phone.store.read().couple?.since }
        _ = await leo.engine.sync()
        try leo.store.update { $0.setSince("2024-02-14") }
        _ = await leo.engine.sync()
        _ = await maya.engine.sync()
        XCTAssertEqual(since(maya), "2024-02-14")
        try maya.store.update { $0.setSince("2024-02-15") }
        _ = await maya.engine.sync()
        _ = await leo.engine.sync()
        XCTAssertEqual(since(leo), "2024-02-15")
        // Both change it at once, one of them offline. The last one to reach iCloud counts, on both phones.
        await space.set(offline: true)
        try leo.store.update { $0.setSince("2020-01-01") }
        _ = await leo.engine.sync()
        await space.set(offline: false)
        try maya.store.update { $0.setSince("2021-01-01") }
        _ = await maya.engine.sync()
        _ = await leo.engine.sync()
        _ = await maya.engine.sync()
        XCTAssertEqual(since(leo), "2020-01-01")
        XCTAssertEqual(since(maya), "2020-01-01")
        try maya.store.update { $0.setSince(nil) }
        _ = await maya.engine.sync()
        _ = await leo.engine.sync()
        XCTAssertNil(since(leo))
        // Something that isn't a day is treated as no date.
        for wrong in ["", "tomorrow", "2024-02-30", "2024-2-3", "-1-01-01"] {
            try await space.write(.since(ArrivedSince(day: wrong)))
            _ = await leo.engine.sync()
            XCTAssertNil(since(leo), wrong)
        }
    }

    func testTheDateGoesWithTheCouple() async throws {
        let (_, leo, _) = try await pair()
        _ = await leo.engine.sync()
        try leo.store.update { $0.setSince("2024-02-14"); $0.stopSharing() }
        XCTAssertNil(leo.store.read().couple)
        try leo.store.update { $0.setSince("2024-02-14") }
        XCTAssertNil(leo.store.read().couple, "nobody to share it with")
    }

    func testAHeartTappedDuringASyncIsSentToo() async throws {
        let (_, leo, maya) = try await pair()
        _ = await leo.engine.sync()
        async let first = maya.engine.sync()
        await Task.yield()
        try maya.store.update { state in state.toggleHeart(state.photos[0].id, at: Date()) }
        async let second = maya.engine.sync()
        _ = await (first, second)
        XCTAssertTrue(maya.store.read().heartsToSend.isEmpty)
        _ = await leo.engine.sync()
        XCTAssertNotNil(leo.store.read().newHeart)
    }

    func testNoSignalThenSendsItselfInOrder() async throws {
        let (space, leo, maya) = try await pair()
        await space.set(offline: true)
        try leo.add("one", minutesAgo: 10)
        try leo.add("two", minutesAgo: 5)
        let failed = await leo.engine.sync()
        XCTAssertEqual(failed.problem, .offline)
        XCTAssertEqual(leo.store.read().waitingToSend.map(\.words), ["one", "two"])
        await space.set(offline: false)
        _ = await leo.engine.sync()
        XCTAssertTrue(leo.store.read().waitingToSend.isEmpty)
        _ = await maya.engine.sync()
        XCTAssertEqual(maya.words, ["two", "one", "first"])
    }

    func testDeleteReachesBothPhones() async throws {
        let (_, leo, maya) = try await pair()
        let id = maya.store.read().photos[0].id
        XCTAssertTrue(maya.hasFile(id))
        try leo.store.update { $0.removePhoto(id) }
        _ = await leo.engine.sync()
        _ = await maya.engine.sync()
        XCTAssertTrue(maya.words.isEmpty)
        XCTAssertFalse(maya.hasFile(id))
    }

    func testOldPhotosLeaveICloudButStayOnBothPhones() async throws {
        let (space, leo, maya) = try await pair()
        _ = await leo.engine.sync()
        for number in 0..<30 { try leo.add("n\(number)", minutesAgo: Double(40 - number)) }
        _ = await leo.engine.sync()
        var left = await space.photos.count
        XCTAssertEqual(left, 31, "nothing is cleared before Maya has it")
        _ = await maya.engine.sync()
        _ = await maya.engine.sync() // tells Leo how far it got
        _ = await leo.engine.sync()
        left = await space.photos.count
        XCTAssertEqual(left, Limits.keptInCloud)
        _ = await maya.engine.sync()
        XCTAssertEqual(maya.words.count, 31)
        XCTAssertEqual(leo.words.count, 31)
    }

    func testStoppingOffline() async throws {
        let (space, leo, maya) = try await pair()
        _ = await leo.engine.sync()
        await space.set(offline: true)
        try leo.store.update { $0.stopSharing() }
        _ = await leo.engine.sync()
        XCTAssertEqual(leo.store.read().toClose.count, 1)
        await space.set(offline: false)
        _ = await leo.engine.sync()
        XCTAssertTrue(leo.store.read().toClose.isEmpty)
        let ended = await maya.engine.sync()
        XCTAssertTrue(ended.ended)
        XCTAssertEqual(maya.words, ["first"], "Maya keeps what she has")
        XCTAssertNil(maya.store.read().widgetPlan(from: Date())[0].theirs)
    }

    func testGuestLeavingClearsTheSpace() async throws {
        let (space, leo, maya) = try await pair()
        _ = await leo.engine.sync()
        try maya.store.update { $0.stopSharing() }
        _ = await maya.engine.sync()
        let ended = await leo.engine.sync()
        XCTAssertTrue(ended.ended)
        let exists = await space.exists
        XCTAssertFalse(exists)
        XCTAssertEqual(leo.store.read().couple?.stage, .ended)
    }

    func testBlockedPersonUsingANewLinkGetsNothing() async throws {
        let space = PretendSpace()
        let leo = try Phone(.host, space), maya = try Phone(.guest, space)
        try leo.store.update { $0.blocked = [BlockedPerson(id: "maya-id", name: "Maya", date: Date())] }
        _ = await leo.engine.sync()
        await space.join(as: "maya-id")
        try maya.add("let me in")
        _ = await maya.engine.sync()
        let report = await leo.engine.sync()
        XCTAssertTrue(report.refused)
        XCTAssertTrue(leo.words.isEmpty)
        XCTAssertNil(leo.store.read().couple)
        let exists = await space.exists
        XCTAssertFalse(exists)
    }

    func testFlaggedPhotoIsCoveredAndStaysOffTheWidget() async throws {
        let (_, _, maya) = try await pair(checker: PretendChecker(isOn: true, flags: true))
        XCTAssertEqual(maya.store.read().photos[0].check, .covered)
        XCTAssertNil(maya.store.read().widgetPlan(from: Date())[0].theirs)
    }

    func testWidgetFetchesButLeavesChecksToTheApp() async throws {
        let (_, leo, maya) = try await pair(checker: PretendChecker(isOn: true, flags: false))
        try leo.add("second")
        _ = await leo.engine.sync()
        _ = await maya.widget.sync()
        XCTAssertEqual(maya.store.read().latestFromPartner?.check, .waiting)
        XCTAssertEqual(maya.store.read().widgetPlan(from: Date())[0].theirs?.words, "first", "not shown until checked")
        _ = await maya.engine.sync()
        XCTAssertEqual(maya.store.read().widgetPlan(from: Date())[0].theirs?.words, "second")
    }

    func testAppAndWidgetFetchingAtOnceKeepOneCopy() async throws {
        let (_, leo, maya) = try await pair()
        for number in 0..<10 { try leo.add("n\(number)") }
        _ = await leo.engine.sync()
        async let first = maya.engine.sync()
        async let second = maya.widget.sync()
        _ = await (first, second)
        XCTAssertEqual(maya.words.count, 11)
    }

    /// Two phones do random things in a random order, sometimes without a signal, and must agree in the end.
    func testAnyOrderEndsTheSame() async throws {
        for seed in 1...40 {
            var dice = SeededDice(seed: UInt64(seed))
            let (space, leo, maya) = try await pair()
            _ = await leo.engine.sync()
            for step in 0..<40 {
                let phone = Bool.random(using: &dice) ? leo : maya
                switch Int.random(in: 0..<8, using: &dice) {
                case 0...2: try phone.add("\(seed)-\(step)", minutesAgo: Double(40 - step) / 10)
                case 3: if let photo = phone.store.read().photos.randomElement(using: &dice) {
                    try phone.store.update { $0.removePhoto(photo.id) }
                    phone.store.deleteFiles([photo.id])
                }
                case 4: await space.set(offline: Bool.random(using: &dice))
                case 5: _ = await phone.widget.sync()
                default: _ = await phone.engine.sync()
                }
            }
            await space.set(offline: false)
            for _ in 0..<4 { _ = await leo.engine.sync(); _ = await maya.engine.sync() }
            XCTAssertEqual(leo.words, maya.words, "seed \(seed)")
            for photo in leo.store.read().photos {
                XCTAssertTrue(leo.hasFile(photo.id) && maya.hasFile(photo.id), "seed \(seed): a photo without its picture")
            }
            // Then one of them leaves or blocks, and the other keeps what they have.
            let (quitter, other) = seed % 2 == 0 ? (leo, maya) : (maya, leo)
            let kept = other.words
            try quitter.store.update { if seed % 3 == 0 { $0.blockPartner(at: Date()) } else { $0.stopSharing() } }
            _ = await quitter.engine.sync()
            _ = await other.engine.sync()
            XCTAssertEqual(other.store.read().couple?.stage, .ended, "seed \(seed)")
            XCTAssertEqual(other.words, kept)
            XCTAssertNil(other.store.read().widgetPlan(from: Date())[0].theirs)
            try? FileManager.default.removeItem(at: leo.store.folder)
            try? FileManager.default.removeItem(at: maya.store.folder)
        }
    }

    // MARK: Saved files

    private func newStore() -> Store { Store(folder: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)) }

    func testDamagedFileFallsBackToTheLastGoodOne() throws {
        let store = newStore()
        try store.update { $0.myName = "Leo" }
        try store.update { $0.replay = false }
        try Data("{\"photos\": [{\"id".utf8).write(to: store.folder.appendingPathComponent("state.json"))
        XCTAssertEqual(store.read().myName, "Leo")
        try store.update { $0.isBarred = false }
        XCTAssertEqual(store.read().myName, "Leo")
    }

    /// Opens a file saved by every version so far. When Format.saved goes up, add an example of the new format to Saved.
    func testFilesFromEveryVersionStillOpen() throws {
        let saved = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Saved")
        let files = try FileManager.default.contentsOfDirectory(at: saved, includingPropertiesForKeys: nil).filter { $0.pathExtension == "json" }
        XCTAssertTrue(files.contains { $0.lastPathComponent == "state-v\(Format.saved).json" }, "no example of the current format")
        for file in files {
            let name = file.lastPathComponent, store = newStore()
            let current = store.folder.appendingPathComponent("state.json"), before = try Data(contentsOf: file)
            try before.write(to: current)
            for step in ["opened", "changed"] {
                let state = store.read()
                XCTAssertEqual(state.version, Format.saved, name)
                XCTAssertEqual(state.photos.map(\.id), ["one", "two", "three"], "\(name) \(step)")
                XCTAssertEqual(state.photos.map(\.words), ["miss you", "", "on my way 🚲"], name)
                XCTAssertEqual(state.photos.map(\.check), [.covered, .clear, .clear], name)
                XCTAssertEqual(state.photos.map(\.delivered), [true, true, false], name)
                XCTAssertEqual(state.couple?.stage, .together, name)
                XCTAssertEqual(state.couple?.partner?.name, "Maya", name)
                XCTAssertEqual(state.couple?.partnerID, "maya-id", name)
                XCTAssertEqual(state.blocked.map(\.name), ["Sam"], name)
                XCTAssertEqual(state.toRemove, ["gone"], name)
                XCTAssertEqual(state.toClose.map(\.space), ["before"], name)
                XCTAssertEqual(state.myPlusUntil, Date(timeIntervalSinceReferenceDate: 900_000_000), name)
                XCTAssertFalse(state.replay, name)
                XCTAssertTrue(state.hasSeenOffer, name)
                XCTAssertEqual(state.myName, "Leo", name)
                if !name.contains("v0") {
                    XCTAssertNotNil(state.photos[1].heartedAt, name)
                    XCTAssertEqual(state.couple?.since, "2024-02-14", name)
                }
                try store.update { $0.isBarred = false }
            }
            let isOld = try JSONDecoder().decode(AppState.self, from: before).version != Format.saved
            XCTAssertEqual(try? Data(contentsOf: store.folder.appendingPathComponent("state-older.json")), isOld ? before : nil, "\(name): the old file is kept once")
            XCTAssertEqual(store.read().bookmark == nil, isOld, "\(name): looks through iCloud again after an update")
        }
    }

    func testAnUpdateFetchesAgainWithoutDoublesOrLosses() async throws {
        let (_, leo, maya) = try await pair()
        try maya.add("answer")
        _ = await maya.engine.sync()
        _ = await leo.engine.sync()
        let before = leo.words
        XCTAssertEqual(before.count, 2)
        try leo.store.update { $0.version = 0 }
        XCTAssertNil(leo.store.read().bookmark)
        _ = await leo.engine.sync()
        XCTAssertEqual(leo.words, before)
        XCTAssertEqual(leo.store.read().version, Format.saved)
        XCTAssertNotNil(leo.store.read().bookmark)
    }

    func testExportHasEverythingAndIsFree() throws {
        let store = newStore(), folder = newStore().folder.appendingPathComponent("copy/Sill photos")
        let noon = Date(timeIntervalSince1970: 1_798_113_600)
        var photos = (0..<30).map { number in
            Photo(id: "p\(number)", space: number < 5 ? "someone before" : "s", fromMe: number % 2 == 0, name: number % 2 == 0 ? "Leo" : "Ma/ya: 🚲", words: number == 0 ? "first" : "",
                  sentAt: noon.addingTimeInterval(Double(number / 2) * 60), zone: "Europe/Madrid")
        }
        photos.append(Photo(id: "same", space: "s", fromMe: true, name: "Leo", words: "", sentAt: noon, zone: "Europe/Madrid"))
        photos.append(Photo(id: "third", space: "s", fromMe: true, name: "Leo", words: "", sentAt: noon, zone: "Europe/Madrid"))
        photos.append(Photo(id: "covered", space: "s", fromMe: false, name: "Maya", words: "", sentAt: noon, zone: "GMT", check: .covered))
        photos.append(Photo(id: "nofile", space: "s", fromMe: false, name: "Maya", words: "", sentAt: noon, zone: "GMT"))
        photos[0].heartedAt = noon
        for photo in photos where photo.id != "nofile" { try Data(photo.id.utf8).write(to: store.photoFile(photo.id)) }
        XCTAssertEqual(try Export.copy(photos, since: "2024-02-14", from: store, to: folder), 32, "no Plus, no partner, and still every photo")
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        XCTAssertEqual(names.filter { $0.hasSuffix(".jpg") }.count, 32)
        XCTAssertTrue(names.contains("2026-12-24 13.00 Leo.jpg"), "\(names.sorted())")
        XCTAssertTrue(names.contains("2026-12-24 13.00 Leo 2.jpg"))
        XCTAssertTrue(names.contains("2026-12-24 13.00 Leo 3.jpg"))
        XCTAssertTrue(names.contains("2026-12-24 13.00 Ma ya  🚲.jpg"))
        let list = try String(contentsOf: folder.appendingPathComponent("photos.txt"), encoding: .utf8)
        XCTAssertTrue(list.contains("2026-12-24 13.00 Leo: first ♥\n"))
        XCTAssertTrue(list.hasPrefix("Together since: 2024-02-14\n"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.photoFile("p0").path), "the original stays")
    }

    func testOneBadPhotoDoesNotLoseTheRest() throws {
        let json = """
        {"photos": [{"id": "broken"}, {"id": "a", "space": "s", "fromMe": true, "name": "Leo", "words": "hi", "sentAt": 1, "zone": "GMT", "check": "clear", "delivered": true, "inCloud": true}], "somethingNew": 4}
        """
        let state = try JSONDecoder().decode(AppState.self, from: Data(json.utf8))
        XCTAssertEqual(state.photos.map(\.id), ["a"])
        XCTAssertTrue(state.replay)
    }

    func testDraftSurvivesClosing() {
        let store = newStore()
        XCTAssertNil(store.draft)
        store.saveDraft(Data([1, 2]), words: "on my way 🚲")
        XCTAssertEqual(store.draft?.words, "on my way 🚲")
        store.deleteDraft()
        XCTAssertNil(store.draft)
    }

    func testFiveThousandPhotosStayQuick() throws {
        let store = newStore()
        try store.update { state in
            state.couple = Couple(space: "s", spaceOwner: "leo", side: .host, stage: .together, me: Person(name: "Leo", zone: "GMT"), partner: Person(name: "Maya", zone: "GMT"))
            state.photos = (0..<5000).map { Photo(id: "\($0)", space: "s", fromMe: $0 % 2 == 0, name: "Leo", words: "hi", sentAt: Date(timeIntervalSince1970: Double($0)), zone: "GMT") }
        }
        let start = Date()
        XCTAssertEqual(store.read().openPhotos(at: Date()).count, 20)
        XCTAssertLessThan(Date().timeIntervalSince(start), 1)
    }
}

/// The same "random" choices every time for the same seed, so a failure can be repeated.
struct SeededDice: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E3779B97F4A7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58476D1CE4E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D049BB133111EB
        return mixed ^ (mixed >> 31)
    }
}
