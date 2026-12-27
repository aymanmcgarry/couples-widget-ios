import CloudKit
import XCTest
@testable import Sill

/// The simulator has no iCloud account, but the records can be made and read without one: what one phone writes, the other must understand.
final class RecordTests: XCTestCase {
    private let cloud = LiveCloud()
    private let noon = Date(timeIntervalSince1970: 1_798_000_000)
    private func couple(_ side: Side) -> Couple {
        Couple(space: "couple-1", spaceOwner: "owner", side: side, stage: .together, me: Person(name: "Leo", zone: "America/Chicago"))
    }
    private func read(_ record: CKRecord, side: Side = .host) -> CloudChanges {
        var changes = CloudChanges()
        cloud.read(record, side: side, into: &changes)
        return changes
    }

    func testAPhotoArrivesAsItWasSent() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "record.jpg")
        try Data([1, 2, 3]).write(to: file)
        for side in Side.both {
            let photo = Photo(id: "a", space: "couple-1", fromMe: true, name: "Leo", words: "miss you", sentAt: noon, zone: "Europe/Madrid", frame: "firstLight")
            let record = cloud.record(for: photo, file: file, in: couple(side))
            XCTAssertEqual(record.recordID.zoneID, CKRecordZone.ID(zoneName: "couple-1", ownerName: "owner"))
            let arrived = try XCTUnwrap(read(record).photos.first)
            XCTAssertEqual(arrived, ArrivedPhoto(id: "a", side: side, words: "miss you", sentAt: noon, zone: "Europe/Madrid", file: file, frame: "firstLight"))
        }
    }

    func testAPersonArrivesAsSaved() {
        for side in Side.both {
            let person = Person(name: "Maya", zone: "Europe/Madrid", plusUntil: noon, seenThrough: noon.addingTimeInterval(-60), hasLeft: side == .guest, format: Format.cloud)
            let record = cloud.record(for: person, side: side, in: CKRecordZone.ID(zoneName: "z", ownerName: "o"))
            XCTAssertEqual(read(record).people, [side: person])
        }
        let long = cloud.record(for: Person(name: String(repeating: "x", count: 60), zone: "GMT"), side: .host, in: CKRecordZone.ID(zoneName: "z", ownerName: "o"))
        XCTAssertEqual(read(long).people[.host]?.name.count, Limits.name)
        XCTAssertNil(read(long).people[.host]?.plusUntil)
    }

    func testHeartsAndTakingThemBack() {
        XCTAssertEqual(read(cloud.heart(on: "a", at: noon, in: couple(.guest))).hearts, [ArrivedHeart(photo: "a", side: .guest, at: noon)])
        XCTAssertEqual(read(cloud.heart(on: "a", at: nil, in: couple(.host))).hearts, [ArrivedHeart(photo: "a", side: .host, at: nil)])
        XCTAssertEqual(cloud.heart(on: "a", at: nil, in: couple(.host)).recordID, cloud.heart(on: "a", at: noon, in: couple(.guest)).recordID, "one heart per photo")
    }

    func testTheDateAndRemovingIt() {
        XCTAssertEqual(read(cloud.togetherSince("2024-02-14", in: couple(.host))).since?.day, "2024-02-14")
        XCTAssertEqual(cloud.togetherSince(nil, in: couple(.host))["since"] as? String, "", "a missing field would keep the old date in iCloud")
    }

    func testADeletedPhoto() { XCTAssertEqual(read(cloud.removedMark("a", in: couple(.host))).removed, ["a"]) }

    /// Each side listens for the record the other one writes. Were they the same, nobody would hear about photos.
    func testAlertsListenToTheOtherSide() {
        let zone = CKRecordZone.ID(zoneName: "z", ownerName: "o")
        for side in Side.both {
            let subscription = LiveCloud.subscription(for: side)
            XCTAssertEqual(subscription.recordType, cloud.arrival(for: side, in: zone).recordType)
            XCTAssertNotEqual(subscription.recordType, cloud.arrival(for: side.other, in: zone).recordType)
            XCTAssertEqual(subscription.notificationInfo?.shouldSendContentAvailable, true)
            XCTAssertEqual(subscription.notificationInfo?.soundName, "default")
        }
    }

    /// Only the photo, its words, the reason and iCloud's code for the sender. Never whether Apple's check flagged it.
    func testAReportHoldsNothingElse() {
        let record = cloud.record(for: PhotoReport(photoFile: URL(filePath: "/tmp/x.jpg"), words: "w", reason: "bullying", senderID: "s"))
        XCTAssertEqual(Set(record.allKeys()), ["picture", "words", "reason", "sender"])
        XCTAssertEqual(record["words"] as? String, "w")
        XCTAssertEqual(record["reason"] as? String, "bullying")
        XCTAssertEqual(record["sender"] as? String, "s")
    }

    func testBatchesHoldEverythingOnce() {
        let ids = (0..<401).map(String.init), batches = cloud.inBatches(ids)
        XCTAssertEqual(batches.flatMap { $0 }, ids)
        XCTAssertTrue(batches.allSatisfy { $0.count <= 400 })
    }

    func testICloudsErrorsBecomeOurs() async {
        for (code, problem) in [(CKError.Code.networkUnavailable, CloudProblem.offline), (.networkFailure, .offline), (.serviceUnavailable, .offline), (.requestRateLimited, .offline), (.zoneBusy, .offline),
                                (.notAuthenticated, .signedOut), (.quotaExceeded, .storageFull), (.zoneNotFound, .spaceGone), (.userDeletedZone, .spaceGone)] {
            do {
                try await cloud.translate { () async throws -> Void in throw CKError(code) }
                XCTFail("nothing thrown")
            } catch { XCTAssertEqual(error as? CloudProblem, problem, "\(code.rawValue)") }
        }
    }
}
