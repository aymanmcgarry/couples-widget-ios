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
}
