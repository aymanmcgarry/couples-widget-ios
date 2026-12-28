import XCTest
@testable import SillCore

/// What a sync tells the app, and what it leaves behind on the phone.
final class SyncTests: XCTestCase {
    private func joined(checker: PretendChecker = PretendChecker()) async throws -> (PretendSpace, Phone, Phone) {
        let space = PretendSpace()
        let leo = try Phone(.host, space), maya = try Phone(.guest, space, checker: checker)
        await space.join(as: "maya-id")
        _ = await maya.engine.sync()
        _ = await leo.engine.sync()
        return (space, leo, maya)
    }

    func testAQuietSyncReportsNothing() async throws {
        let (_, leo, _) = try await joined()
        let report = await leo.engine.sync()
        XCTAssertEqual(report.newPhotos, 0)
        XCTAssertFalse(report.partnerJoined || report.ended || report.refused)
        XCTAssertNil(report.problem)
        XCTAssertNotNil(leo.store.read().lastSync)
    }

    func testNoSignalIsNoNews() async throws {
        let (space, leo, _) = try await joined()
        await space.set(offline: true)
        let report = await leo.engine.sync()
        XCTAssertEqual(report.newPhotos, 0)
        XCTAssertFalse(report.partnerJoined || report.ended || report.refused)
        XCTAssertEqual(report.problem, .offline)
    }

    func testTwoRunsAddUp() {
        let news = SyncReport(newPhotos: 1, partnerJoined: true, ended: true, refused: true, problem: .offline)
        for (first, second) in [(news, SyncReport()), (SyncReport(), news)] {
            var sum = first
            sum.add(second)
            XCTAssertEqual(sum.newPhotos, 1)
            XCTAssertTrue(sum.partnerJoined)
            XCTAssertTrue(sum.ended)
            XCTAssertTrue(sum.refused)
            XCTAssertEqual(sum.problem, second.problem, "the last run counts")
        }
        var sum = news
        sum.add(news)
        XCTAssertEqual(sum.newPhotos, 2)
    }

    func testBothSizesOfAPhotoArrive() async throws {
        let (_, leo, maya) = try await joined()
        let id = try leo.add("hi")
        _ = await leo.engine.sync()
        let report = await maya.engine.sync()
        XCTAssertEqual(report.newPhotos, 1)
        XCTAssertEqual(try Data(contentsOf: maya.store.photoFile(id)), Data("hi".utf8))
        XCTAssertEqual(try Data(contentsOf: maya.store.smallFile(id)), Data("hi".utf8), "the widget needs the small one")
        XCTAssertEqual(maya.store.read().photos.map(\.check), [.clear])
    }

    func testMyOwnPhotosAreNoNews() async throws {
        let (space, leo, _) = try await joined()
        try leo.add("hi")
        _ = await leo.engine.sync()
        let second = try Phone(.host, space)
        let report = await second.engine.sync()
        XCTAssertEqual(second.words, ["hi"])
        XCTAssertEqual(report.newPhotos, 0)
    }

    func testStoppingReachesBothPhones() async throws {
        let (space, leo, maya) = try await joined()
        try leo.store.update { $0.stopSharing() }
        let mine = await leo.engine.sync()
        XCTAssertFalse(mine.ended, "no surprise for the one who stopped")
        XCTAssertTrue(leo.store.read().toClose.isEmpty)
        let closed = await space.closed
        XCTAssertEqual(closed, 1)
        let theirs = await maya.engine.sync()
        XCTAssertTrue(theirs.ended)
        XCTAssertEqual(maya.store.read().couple?.stage, .ended)
        let after = await maya.engine.sync()
        XCTAssertFalse(after.ended, "said once")
    }

    func testABlockedPersonWhoJoinsIsRefused() async throws {
        let space = PretendSpace(), leo = try Phone(.host, space)
        try leo.store.update { $0.blocked = [BlockedPerson(id: "ex", name: "Ex", date: .now)] }
        await space.join(as: "ex")
        let report = await leo.engine.sync()
        XCTAssertTrue(report.refused)
        XCTAssertFalse(report.partnerJoined)
        XCTAssertNil(leo.store.read().couple)
        let exists = await space.exists
        XCTAssertFalse(exists, "closed at once, not at the next sync")
    }

    func testTheWidgetOnlyReads() async throws {
        let (space, leo, maya) = try await joined()
        try leo.add("hi")
        try leo.store.update { $0.toClose = [SpaceToClose(space: "old", spaceOwner: "leo", side: .guest)] }
        let before = await space.log.count
        _ = await leo.widget.sync()
        let after = await space.log.count, closed = await space.closed
        XCTAssertEqual(before, after)
        XCTAssertEqual(closed, 0)
        XCTAssertEqual(leo.store.read().waitingToSend.count, 1)
        _ = maya
    }

    func testAPhotoThatCameBeforeAProblemIsStillChecked() async throws {
        let (space, leo, maya) = try await joined(checker: PretendChecker(isOn: true, flags: false))
        try leo.add("hi")
        _ = await leo.engine.sync()
        _ = await maya.widget.sync()
        XCTAssertEqual(maya.store.read().photos[0].check, .waiting)
        await space.set(offline: true)
        let report = await maya.engine.sync()
        XCTAssertEqual(report.problem, .offline)
        XCTAssertEqual(maya.store.read().photos[0].check, .clear)
    }

    func testAPhotoDeletedOnTheOtherPhoneTakesItsFilesAlong() async throws {
        let (_, leo, maya) = try await joined()
        let id = try leo.add("hi")
        _ = await leo.engine.sync()
        _ = await maya.engine.sync()
        try maya.store.update { $0.removePhoto(id) }
        _ = await maya.engine.sync()
        XCTAssertTrue(maya.store.read().toRemove.isEmpty)
        _ = await leo.engine.sync()
        XCTAssertFalse(leo.hasFile(id))
        XCTAssertFalse(FileManager.default.fileExists(atPath: leo.store.smallFile(id).path))
    }

    func testAFailedCheckCoversThePhoto() async throws {
        let (_, leo, maya) = try await joined(checker: PretendChecker(isOn: true, fails: true))
        try leo.add("hi")
        _ = await leo.engine.sync()
        _ = await maya.engine.sync()
        XCTAssertEqual(maya.store.read().photos[0].check, .covered)
    }

    func testMyNameIsSentOnce() async throws {
        let (space, leo, _) = try await joined()
        func people() async -> Int { await space.log.filter { if case .person = $0 { true } else { false } }.count }
        let before = await people()
        try leo.store.update { $0.rename("Leonard") }
        _ = await leo.engine.sync()
        XCTAssertFalse(leo.store.read().personNeedsSaving)
        _ = await leo.engine.sync()
        let after = await people()
        XCTAssertEqual(after, before + 1)
    }

    func testAnUnknownProblemIsReported() async throws {
        let (space, leo, _) = try await joined()
        let cloud = PretendCloud(space: space) { _ in throw CocoaError(.fileReadUnknown) }
        let report = await Engine(store: leo.store, cloud: cloud, checker: PretendChecker()) { _ in nil }.sync()
        guard case .other = report.problem else { return XCTFail("\(String(describing: report.problem))") }
    }

    func testAPhotoDeletedWhileItIsSentIsTakenBack() async throws {
        let (space, leo, _) = try await joined()
        let id = try leo.add("oops"), store = leo.store
        let cloud = PretendCloud(space: space) { if $0 == "send" { try store.update { $0.removePhoto(id) } } }
        let engine = Engine(store: store, cloud: cloud, checker: PretendChecker()) { try? Data(contentsOf: $0) }
        _ = await engine.sync()
        XCTAssertEqual(store.read().toRemove, [id])
        _ = await engine.sync()
        let left = await space.photos.count
        XCTAssertEqual(left, 0)
        XCTAssertTrue(store.read().photos.isEmpty)
    }

    /// A photo sent while a run is past sending goes with one more run, not at the next opening of the app.
    func testAskingDuringARunMakesOneMore() async throws {
        let (space, leo, _) = try await joined()
        let looks = Looks(), store = leo.store
        let cloud = PretendCloud(space: space) { step in
            guard step == "changes", await looks.add() == 1 else { return }
            await looks.askAgain()
        }
        let engine = Engine(store: store, cloud: cloud, checker: PretendChecker()) { try? Data(contentsOf: $0) }
        await looks.prepare {
            _ = try? leo.add("one more")
            for _ in 0..<3 { Task { await engine.sync() } }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        _ = await engine.sync()
        let count = await looks.count
        XCTAssertEqual(count, 2, "one more run for all three")
        XCTAssertTrue(store.read().waitingToSend.isEmpty)
    }

    func testClearedPhotosAreClearedOnce() async throws {
        let (_, leo, maya) = try await joined()
        for number in 0..<25 { try leo.add("n\(number)", minutesAgo: Double(40 - number)) }
        _ = await leo.engine.sync()
        _ = await maya.engine.sync()
        _ = await maya.engine.sync()
        _ = await leo.engine.sync()
        XCTAssertEqual(leo.store.read().photos.filter { !$0.inCloud }.count, 5)
        XCTAssertTrue(leo.store.read().photosToClear().isEmpty)
    }
}

private actor Looks {
    private(set) var count = 0
    private var ask: @Sendable () async -> Void = {}
    func add() -> Int { count += 1; return count }
    func prepare(_ ask: @escaping @Sendable () async -> Void) { self.ask = ask }
    func askAgain() async { await ask() }
}
