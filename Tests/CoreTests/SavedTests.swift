import XCTest
@testable import SillCore

/// The saved file, the limits people were promised, and small rules around photos and hearts.
final class SavedTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_798_126_860)

    private func couple(_ stage: Couple.Stage = .together) -> Couple {
        Couple(space: "s", spaceOwner: "o", side: .host, stage: stage, me: Person(name: "Leo", zone: "GMT"), partner: Person(name: "Maya", zone: "GMT"), partnerID: "maya-id", inviteURL: URL(string: "https://x"))
    }
    private func photo(_ id: String, mine: Bool, hoursAgo: Double = 1, space: String = "s") -> Photo {
        Photo(id: id, space: space, fromMe: mine, name: "", words: "", sentAt: now.addingTimeInterval(-hoursAgo * 3600), zone: "GMT")
    }
    private func arrived(_ id: String, minutesAgo: Double, frame: String? = nil) -> ArrivedPhoto {
        ArrivedPhoto(id: id, side: .guest, words: "", sentAt: now.addingTimeInterval(-minutesAgo * 60), zone: "GMT", file: URL(fileURLWithPath: "/x"), frame: frame)
    }

    // MARK: The file

    func testNothingInTheFileIsForgotten() throws {
        let space = SpaceToClose(space: "old", spaceOwner: "o", side: .guest)
        let full = AppState(version: 1, couple: couple(), photos: [photo("a", mine: true)], blocked: [BlockedPerson(id: "x", name: "Ex", date: now)], toClose: [space],
                            toRemove: ["b"], bookmark: Data([1]), myPlusUntil: now, replay: false, faces: Faces(me: .woman, partner: .woman), personNeedsSaving: true,
                            lastSync: now, hasSeenWidgetGuide: true, hasSeenOffer: true, isBarred: true, myName: "Leo")
        XCTAssertEqual(try JSONDecoder().decode(AppState.self, from: JSONEncoder().encode(full)), full)
    }

    func testAnEmptyFileIsANewPhone() throws {
        let empty = try JSONDecoder().decode(AppState.self, from: Data("{}".utf8))
        XCTAssertEqual(empty.version, 0)
        XCTAssertEqual(empty.migrated(), AppState())
        XCTAssertEqual(try JSONDecoder().decode(AppState.self, from: Data(#"{"version":1}"#.utf8)), AppState())
        XCTAssertTrue(AppState().replay)
        XCTAssertFalse(AppState().hasSeenWidgetGuide || AppState().hasSeenOffer || AppState().isBarred || AppState().personNeedsSaving)
        XCTAssertEqual(AppState().faces, Faces(me: .man, partner: .woman))
    }

    func testAnUpdateTellsThePartner() {
        XCTAssertTrue(AppState(version: 0, couple: couple()).migrated().personNeedsSaving)
        XCTAssertFalse(AppState(version: 0).migrated().personNeedsSaving)
    }

    /// Raising one of these is a decision. See `Format`.
    func testTheFormatsAreTheOnesInUse() {
        XCTAssertEqual(Format.saved, 1)
        XCTAssertEqual(Format.cloud, 1)
    }

    /// The store page and the price page name these.
    func testTheLimitsAreTheOnesPromised() {
        XCTAssertEqual(Limits.words, 30)
        XCTAssertEqual(Limits.name, 20)
        XCTAssertEqual(Limits.freePhotos, 20)
        XCTAssertEqual(Limits.keptInCloud, 20)
        XCTAssertEqual(Limits.sameHour, 45)
        XCTAssertEqual(Limits.pairedPhotos, 400)
        XCTAssertEqual(Limits.replayAfter, 86_400)
        XCTAssertEqual(Limits.replayStep, 21_600)
    }

    func testSides() {
        XCTAssertEqual(Side.both, [.host, .guest])
        XCTAssertEqual(Side.host.other, .guest)
        XCTAssertEqual(Side.guest.other, .host)
    }

    // MARK: Newest photos

    func testTheNewestFromEachOfUs() {
        let state = AppState(couple: couple(), photos: [
            photo("mine", mine: true, hoursAgo: 3), photo("theirs", mine: false, hoursAgo: 4), photo("older", mine: true, hoursAgo: 5),
            photo("ex mine", mine: true, hoursAgo: 1, space: "before"), photo("ex theirs", mine: false, hoursAgo: 2, space: "before"),
        ])
        XCTAssertEqual(state.latestFromMe?.id, "mine")
        XCTAssertEqual(state.latestFromPartner?.id, "theirs")
        XCTAssertNil(AppState(photos: state.photos).latestFromMe)
        XCTAssertNil(AppState(photos: state.photos).latestFromPartner)
    }

    func testPhotosOfTheSameMomentKeepTheirOrder() {
        for ids in [["a", "b"], ["b", "a"]] {
            XCTAssertEqual(AppState(photos: ids.map { photo($0, mine: true) }).album.map(\.id), ["b", "a"])
        }
    }

    // MARK: Merging

    func testAnEmptyLookChangesNothing() {
        var state = AppState(couple: couple())
        XCTAssertEqual(state.merge(CloudChanges()), MergeResult(toSave: [], toDelete: [], partnerJoined: false, ended: false, refused: false))
        XCTAssertEqual(state, AppState(couple: couple()))
    }

    func testTheInviteLinkIsForgottenOnceUsed() {
        var state = AppState(couple: couple(.inviting))
        XCTAssertTrue(state.merge(CloudChanges(people: [.guest: Person(name: "Maya", zone: "GMT")])).partnerJoined)
        XCTAssertNil(state.couple?.inviteURL)
    }

    func testPhotosArriveInOrderAndTellHowFarWeGot() {
        var state = AppState(couple: couple())
        let result = state.merge(CloudChanges(photos: [arrived("new", minutesAgo: 1), arrived("old", minutesAgo: 9, frame: String(repeating: "x", count: 60))]))
        XCTAssertEqual(result.toSave.map(\.id), ["old", "new"])
        XCTAssertEqual(state.photos.map(\.id), ["old", "new"])
        XCTAssertEqual(state.photos[0].frame?.count, 40)
        XCTAssertEqual(state.couple?.me.seenThrough, now.addingTimeInterval(-60))
        XCTAssertTrue(state.personNeedsSaving)
        state.personNeedsSaving = false
        _ = state.merge(CloudChanges(photos: [arrived("late", minutesAgo: 5)]))
        XCTAssertEqual(state.couple?.me.seenThrough, now.addingTimeInterval(-60), "never goes back")
        XCTAssertFalse(state.personNeedsSaving)
    }

    func testADateSetHereWinsUntilItIsSent() {
        var state = AppState(couple: couple())
        state.couple?.sinceIsWaiting = false
        _ = state.merge(CloudChanges(since: ArrivedSince(day: "2024-02-14")))
        XCTAssertEqual(state.couple?.since, "2024-02-14")
        state.setSince("2023-01-01")
        _ = state.merge(CloudChanges(since: ArrivedSince(day: "2022-02-02")))
        XCTAssertEqual(state.couple?.since, "2023-01-01")
    }

    func testBlockingKeepsWhoItWas() {
        var state = AppState(couple: couple())
        state.blocked = [BlockedPerson(id: "new-id", name: "Ex", date: now)]
        XCTAssertTrue(state.merge(CloudChanges(partnerID: "new-id")).refused)
        XCTAssertNil(state.couple)
        XCTAssertEqual(state.toClose.map(\.space), ["s"])
    }

    func testStoppingLeavesNothingToTell() {
        var state = AppState(couple: couple(), toRemove: ["a"], bookmark: Data([1]), personNeedsSaving: true)
        state.stopSharing()
        XCTAssertFalse(state.personNeedsSaving)
        XCTAssertTrue(state.toRemove.isEmpty)
        XCTAssertNil(state.bookmark)
    }

    func testOnlyMySentPhotosInThisSpaceAreCleared() {
        var state = AppState(couple: couple(), photos: (0..<30).map { photo("m\($0)", mine: true, hoursAgo: Double($0) + 1) } + [photo("t", mine: false, hoursAgo: 50), photo("ex", mine: true, hoursAgo: 50, space: "before"), photo("gone", mine: true, hoursAgo: 50)])
        state.photos[32].inCloud = false
        state.couple?.partner?.seenThrough = now.addingTimeInterval(-25 * 3600)
        XCTAssertEqual(state.photosToClear(), (24..<30).map { "m\($0)" })
    }

    // MARK: Hearts

    func testTheNewestHeartIsShownFirst() {
        var state = AppState(couple: couple(), photos: [photo("old", mine: true, hoursAgo: 5), photo("new", mine: true, hoursAgo: 2), photo("ex", mine: true, space: "before")])
        for index in 0...2 { state.photos[index].heartIsNew = true }
        XCTAssertEqual(state.newHeart?.id, "new")
    }

    func testAHeartTappedHereWinsUntilItIsSent() {
        var state = AppState(couple: couple(), photos: [photo("a", mine: false)])
        state.photos[0].heartIsWaiting = false
        _ = state.merge(CloudChanges(hearts: [ArrivedHeart(photo: "a", side: .host, at: now)]))
        XCTAssertEqual(state.photos[0].heartedAt, now)
        state.toggleHeart("a", at: now)
        _ = state.merge(CloudChanges(hearts: [ArrivedHeart(photo: "a", side: .host, at: now)]))
        XCTAssertNil(state.photos[0].heartedAt)
    }
}
