import XCTest
@testable import SillCore

/// One pretend iCloud space that two phones share, with the same rules as the real one.
actor PretendSpace {
    enum Item { case person(Side, Person), photo(ArrivedPhoto), removed(String) }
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

    func account() async -> CloudAccount { .ready }
    func createSpace(me: Person) async throws -> NewSpace { NewSpace(space: "s", spaceOwner: "leo", inviteURL: URL(string: "https://x")!) }
    func newLink(for couple: Couple) async throws -> URL { URL(string: "https://y")! }
    func join(_ invitation: Invitation, me: Person) async throws -> SpaceToClose { SpaceToClose(space: "s", spaceOwner: "leo", side: .guest) }
    func existingCouple() async throws -> Couple? { nil }
    func save(_ person: Person, in couple: Couple, tellPartner: Bool) async throws { try await space.write(.person(couple.side, person)) }
    func send(_ photo: Photo, file: URL, in couple: Couple) async throws {
        try await space.write(.photo(ArrivedPhoto(id: photo.id, side: couple.side, words: photo.words, sentAt: photo.sentAt, zone: photo.zone, file: file)))
    }
    func remove(_ ids: [String], in couple: Couple) async throws {
        for id in ids { try await space.write(.removed(id)) }
        try await space.delete(ids)
    }
    func clear(_ ids: [String], in couple: Couple) async throws { try await space.delete(ids) }
    func changes(in couple: Couple, since bookmark: Data?) async throws -> CloudChanges {
        try await space.read(from: bookmark.flatMap { Int(String(decoding: $0, as: UTF8.self)) } ?? 0, side: couple.side)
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
    func isSensitive(_ file: URL) async throws -> Bool { flags }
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
            $0.photos.append(Photo(id: id, space: "s", fromMe: true, name: "", words: words, sentAt: Date().addingTimeInterval(-minutesAgo * 60), zone: "GMT", delivered: false))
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

    func testUnreadableStateIsKeptAside() throws {
        let store = Store(folder: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        try Data("broken".utf8).write(to: store.folder.appendingPathComponent("state.json"))
        try store.update { $0.replay = false }
        XCTAssertEqual(try Data(contentsOf: store.folder.appendingPathComponent("state-unreadable.json")), Data("broken".utf8))
    }
}
