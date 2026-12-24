import XCTest
@testable import SillCore

final class CoreTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_798_126_860) // Dec 24, 2026, 15:41 UTC: 9:41 AM in Chicago
    let chicago = "America/Chicago", madrid = "Europe/Madrid"

    func couple(_ stage: Couple.Stage = .together, side: Side = .host) -> Couple {
        Couple(space: "s1", spaceOwner: "me", side: side, stage: stage,
               me: Person(name: "Leo", zone: chicago),
               partner: stage == .inviting ? nil : Person(name: "Maya", zone: madrid), partnerID: "maya-id")
    }

    func photo(_ id: String, mine: Bool, hoursAgo: Double, space: String = "s1", check: PhotoCheck = .clear) -> Photo {
        Photo(id: id, space: space, fromMe: mine, name: mine ? "Leo" : "Maya", words: "", sentAt: now.addingTimeInterval(-hoursAgo * 3600), zone: chicago, check: check)
    }

    func arrived(_ id: String, _ side: Side, minutesAgo: Double = 5) -> ArrivedPhoto {
        ArrivedPhoto(id: id, side: side, words: "miss you", sentAt: now.addingTimeInterval(-minutesAgo * 60), zone: madrid, file: URL(fileURLWithPath: "/x"))
    }

    // MARK: Joining and receiving

    func testPartnerJoins() {
        var state = AppState(couple: couple(.inviting))
        let result = state.merge(CloudChanges(people: [.guest: Person(name: "Maya", zone: madrid)], partnerID: "maya-id"))
        XCTAssertTrue(result.partnerJoined)
        XCTAssertEqual(state.couple?.stage, .together)
        XCTAssertEqual(state.couple?.partner?.name, "Maya")
    }

    func testPhotoArrivesOnceEvenIfFetchedTwice() {
        var state = AppState(couple: couple())
        let changes = CloudChanges(photos: [arrived("a", .guest)], bookmark: Data([1]))
        XCTAssertEqual(state.merge(changes).toSave.count, 1)
        XCTAssertEqual(state.merge(changes).toSave.count, 0)
        XCTAssertEqual(state.photos.count, 1)
        XCTAssertEqual(state.photos[0].check, .waiting)
        XCTAssertEqual(state.photos[0].name, "Maya")
        XCTAssertTrue(state.personNeedsSaving)
        XCTAssertEqual(state.couple?.me.seenThrough, state.photos[0].sentAt)
        XCTAssertEqual(state.bookmark, Data([1]))
    }

    func testOwnPhotoOnSecondDeviceIsMine() {
        var state = AppState(couple: couple())
        _ = state.merge(CloudChanges(photos: [arrived("a", .host)]))
        XCTAssertTrue(state.photos[0].fromMe)
        XCTAssertFalse(state.personNeedsSaving)
    }

    func testUnreadablePictureIsSkipped() {
        var state = AppState(couple: couple())
        var bad = arrived("a", .guest); bad.file = nil
        XCTAssertTrue(state.merge(CloudChanges(photos: [bad])).toSave.isEmpty)
        XCTAssertTrue(state.photos.isEmpty)
    }

    func testLongWordsAreCutOnArrival() {
        var state = AppState(couple: couple())
        var long = arrived("a", .guest); long.words = String(repeating: "x", count: 500)
        _ = state.merge(CloudChanges(photos: [long]))
        XCTAssertEqual(state.photos[0].words.count, Limits.words)
    }

    // MARK: Deleting

    func testDeletedOnBothPhones() {
        var state = AppState(couple: couple(), photos: [photo("a", mine: false, hoursAgo: 1), photo("b", mine: true, hoursAgo: 2)])
        XCTAssertEqual(state.merge(CloudChanges(removed: ["a"])).toDelete, ["a"])
        XCTAssertEqual(state.photos.map(\.id), ["b"])
        state.removePhoto("b")
        XCTAssertEqual(state.toRemove, ["b"])
        XCTAssertTrue(state.merge(CloudChanges(photos: [arrived("b", .host)])).toSave.isEmpty)
    }

    func testDeletingAnUnsentPhotoTellsNobody() {
        var unsent = photo("a", mine: true, hoursAgo: 0); unsent.delivered = false
        var state = AppState(couple: couple(), photos: [unsent])
        state.removePhoto("a")
        XCTAssertTrue(state.toRemove.isEmpty)
        XCTAssertTrue(state.waitingToSend.isEmpty)
    }

    // MARK: Clearing iCloud

    func testClearingWaitsUntilThePartnerHasThem() {
        var state = AppState(couple: couple(), photos: (0..<25).map { photo("m\($0)", mine: true, hoursAgo: Double($0)) })
        XCTAssertEqual(state.photosToClear(), [])
        state.couple?.partner?.seenThrough = now.addingTimeInterval(-22 * 3600)
        XCTAssertEqual(state.photosToClear(), ["m22", "m23", "m24"])
        state.couple?.partner?.seenThrough = now
        XCTAssertEqual(state.photosToClear(), ["m20", "m21", "m22", "m23", "m24"])
        XCTAssertEqual(state.photos.count, 25)
    }

    // MARK: Stopping and blocking

    func testPartnerLeaving() {
        for changes in [CloudChanges(spaceIsGone: true), CloudChanges(partnerIsGone: true),
                        CloudChanges(people: [.guest: Person(name: "", zone: "GMT", hasLeft: true)])] {
            var state = AppState(couple: couple(), photos: [photo("a", mine: false, hoursAgo: 1)])
            XCTAssertTrue(state.merge(changes).ended)
            XCTAssertEqual(state.couple?.stage, .ended)
            XCTAssertEqual(state.couple?.partner?.name, "Maya")
            XCTAssertEqual(state.photos.count, 1, "photos stay on the phone")
            XCTAssertNil(state.widgetPlan(from: now)[0].theirs, "but leave the widget")
            XCTAssertNil(state.widgetPlan(from: now)[0].mine)
        }
    }

    func testHostClearsICloudWhenThePartnerLeaves() {
        var state = AppState(couple: couple())
        _ = state.merge(CloudChanges(partnerIsGone: true))
        XCTAssertEqual(state.toClose.count, 1)
        state.stopSharing()
        XCTAssertEqual(state.toClose.count, 1)
        var guest = AppState(couple: couple(side: .guest))
        _ = guest.merge(CloudChanges(spaceIsGone: true))
        XCTAssertTrue(guest.toClose.isEmpty)
    }

    func testNobodyJoinedYetIsNotLeaving() {
        var state = AppState(couple: couple(.inviting))
        XCTAssertFalse(state.merge(CloudChanges(partnerIsGone: true)).ended)
        XCTAssertEqual(state.couple?.stage, .inviting)
    }

    func testStopSharing() {
        var unsent = photo("u", mine: true, hoursAgo: 0); unsent.delivered = false
        var state = AppState(couple: couple(), photos: [photo("a", mine: false, hoursAgo: 1), unsent], bookmark: Data([1]))
        state.stopSharing()
        XCTAssertNil(state.couple)
        XCTAssertNil(state.bookmark)
        XCTAssertEqual(state.photos.map(\.id), ["a"])
        XCTAssertEqual(state.toClose, [SpaceToClose(space: "s1", spaceOwner: "me", side: .host)])
    }

    func testBlockedPersonCannotJoinAgain() {
        var state = AppState(couple: couple())
        state.blockPartner(at: now)
        XCTAssertNil(state.couple)
        XCTAssertTrue(state.isBlocked("maya-id"))
        state.couple = couple(.inviting)
        state.couple?.partnerID = nil
        let result = state.merge(CloudChanges(people: [.guest: Person(name: "Someone new", zone: madrid)], photos: [arrived("z", .guest)], partnerID: "maya-id"))
        XCTAssertTrue(result.refused)
        XCTAssertNil(state.couple)
        XCTAssertTrue(state.photos.isEmpty)
        XCTAssertEqual(state.toClose.count, 2)
    }

    // MARK: Plus

    func testPlusCoversBothUntilTheyStop() {
        var state = AppState(couple: couple())
        XCTAssertFalse(state.hasPlus(at: now))
        state.couple?.partner?.plusUntil = now.addingTimeInterval(60)
        XCTAssertTrue(state.hasPlus(at: now))
        XCTAssertFalse(state.hasPlus(at: now.addingTimeInterval(61)))
        state.couple?.stage = .ended
        XCTAssertFalse(state.hasPlus(at: now))
        state.myPlusUntil = now.addingTimeInterval(60)
        XCTAssertTrue(state.hasPlus(at: now))
    }

    func testFreeOpensTheNewestTwenty() {
        var state = AppState(couple: couple(), photos: (0..<54).map { photo("p\($0)", mine: $0 % 2 == 0, hoursAgo: Double($0)) }.shuffled())
        XCTAssertEqual(state.openPhotos(at: now).map(\.id), (0..<20).map { "p\($0)" })
        XCTAssertEqual(state.olderPhotoCount(at: now), 34)
        state.myPlusUntil = now.addingTimeInterval(60)
        XCTAssertEqual(state.olderPhotoCount(at: now), 0)
    }

    // MARK: Widgets

    func testWidgetNeverShowsFlaggedOrUncheckedPhotos() {
        let state = AppState(couple: couple(), photos: [
            photo("waiting", mine: false, hoursAgo: 1, check: .waiting), photo("covered", mine: false, hoursAgo: 2, check: .covered),
            photo("uncovered", mine: false, hoursAgo: 3, check: .uncovered), photo("ok", mine: false, hoursAgo: 4),
            photo("old partner", mine: false, hoursAgo: 0, space: "s0"),
        ])
        XCTAssertEqual(state.widgetPlan(from: now).map { $0.theirs?.id }, ["ok"])
    }

    func testReplayNeedsPlusAndAQuietDay() {
        var state = AppState(couple: couple(), photos: [photo("new", mine: false, hoursAgo: 30), photo("old1", mine: false, hoursAgo: 90), photo("old2", mine: false, hoursAgo: 99)])
        XCTAssertEqual(state.widgetPlan(from: now).count, 1)
        state.myPlusUntil = now.addingTimeInterval(90 * 24 * 3600)
        let plan = state.widgetPlan(from: now)
        XCTAssertEqual(plan.count, 4)
        XCTAssertEqual(plan.filter(\.isReplay).count, 2)
        XCTAssertEqual(plan.map(\.date), plan.map(\.date).sorted())
        XCTAssertTrue(plan.filter { !$0.isReplay }.allSatisfy { $0.theirs?.id == "new" })
        XCTAssertEqual(state.widgetPlan(from: now.addingTimeInterval(60))[0].theirs, plan[0].theirs, "stays put within a slot")
        state.replay = false
        XCTAssertEqual(state.widgetPlan(from: now).count, 1)
        state.replay = true
        state.photos.append(photo("fresh", mine: false, hoursAgo: 1))
        XCTAssertEqual(state.widgetPlan(from: now)[0].theirs?.id, "fresh")
        XCTAssertFalse(state.widgetPlan(from: now)[0].isReplay)
    }

    func testPlusEndingChangesTheWidgetOnTime() {
        var state = AppState(couple: couple(), photos: [photo("new", mine: false, hoursAgo: 1)])
        state.myPlusUntil = now.addingTimeInterval(3600)
        XCTAssertEqual(state.widgetPlan(from: now).map(\.hasPlus), [true, false])
    }

    // MARK: Words and times

    func testTidy() {
        XCTAssertEqual(tidy("  hi\nfrom here ", limit: 30), "hi from here")
        XCTAssertEqual(tidy("👩‍❤️‍👨👩‍❤️‍👨👩‍❤️‍👨", limit: 2), "👩‍❤️‍👨👩‍❤️‍👨")
    }

    func testTimesAreInTheSendersZone() {
        let words = TimeWords(now: now, here: TimeZone(identifier: chicago)!, locale: Locale(identifier: "en_US"))
        XCTAssertEqual(words.clock(in: chicago), "9:41 AM")
        XCTAssertEqual(words.clock(in: madrid), "4:41 PM")
        XCTAssertEqual(words.stampThere(now.addingTimeInterval(-720), zone: madrid), "4:29 PM there")
        XCTAssertEqual(words.stampThere(now.addingTimeInterval(-720), zone: chicago), "9:29 AM")
        XCTAssertEqual(words.stamp(now.addingTimeInterval(-2 * 86400), zone: madrid), "Tue 4:41 PM")
        XCTAssertEqual(words.stamp(now.addingTimeInterval(-20 * 86400), zone: madrid), "Dec 4")
        XCTAssertTrue(words.isDay(in: chicago))
        XCTAssertFalse(words.isDay(in: "Asia/Tokyo"))
    }

    func testStateSurvivesSaving() throws {
        var state = AppState(couple: couple(), photos: [photo("a", mine: false, hoursAgo: 1)])
        state.blockPartner(at: now)
        XCTAssertEqual(try JSONDecoder().decode(AppState.self, from: JSONEncoder().encode(state)), state)
    }
}
