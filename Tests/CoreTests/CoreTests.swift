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
        XCTAssertEqual(state.photos.map(\.id), ["a", "u"], "a photo still waiting to be sent is not lost")
        XCTAssertTrue(state.waitingToSend.isEmpty)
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

    func testDeletingEverything() {
        var unsent = photo("u", mine: true, hoursAgo: 0); unsent.delivered = false
        var old = photo("old", mine: false, hoursAgo: 900); old.space = "someone before"
        var state = AppState(couple: couple(), photos: [photo("a", mine: false, hoursAgo: 1), photo("b", mine: true, hoursAgo: 2), unsent, old])
        state.removeAllPhotos()
        XCTAssertTrue(state.photos.isEmpty)
        XCTAssertEqual(state.toRemove.sorted(), ["a", "b"], "only what this partner has comes off both phones")
        XCTAssertNotNil(state.couple, "still sharing")
    }

    func testTheOfferOpensByItselfOnlyOnceAndOnlyAfterPhotosWentBothWays() throws {
        var state = AppState(couple: couple(), photos: [photo("theirs", mine: false, hoursAgo: 2)])
        XCTAssertFalse(state.isOfferDue(at: now), "nothing sent yet")
        state.photos.append(photo("mine", mine: true, hoursAgo: 1))
        XCTAssertTrue(state.isOfferDue(at: now))

        func not(_ why: String, _ edit: (inout AppState) -> Void) {
            var changed = state
            edit(&changed)
            XCTAssertFalse(changed.isOfferDue(at: now), why)
        }
        not("still waiting for a signal") { $0.photos[1].delivered = false }
        not("nothing from them") { $0.photos.removeFirst() }
        not("their only photo is covered") { $0.photos[0].check = .covered }
        not("photos with someone else") { $0.couple?.space = "another" }
        not("nobody has joined") { $0.couple?.stage = .inviting }
        not("they stopped") { $0.couple?.stage = .ended }
        not("I pay") { $0.myPlusUntil = now.addingTimeInterval(60) }
        not("they pay for both") { $0.couple?.partner?.plusUntil = now.addingTimeInterval(60) }
        not("already seen") { $0.hasSeenOffer = true }

        state.hasSeenOffer = true
        state.stopSharing()
        let reopened = try JSONDecoder().decode(AppState.self, from: JSONEncoder().encode(state))
        XCTAssertTrue(reopened.hasSeenOffer, "remembered after closing the app and with a new partner")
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

    func testTheOrderOfOldPhotos() {
        func slot(_ hours: Double) -> Date { Date(timeIntervalSince1970: 1_798_113_600 + hours * 3600) } // from noon UTC, three hours and 41 minutes ago
        var state = AppState(couple: couple(), photos: [photo("new", mine: false, hoursAgo: 30), photo("old1", mine: false, hoursAgo: 90), photo("old2", mine: false, hoursAgo: 99), photo("mine", mine: true, hoursAgo: 40)])
        state.myPlusUntil = now.addingTimeInterval(90 * 24 * 3600)
        var plan = state.widgetPlan(from: now)
        XCTAssertEqual(plan.map(\.theirs?.id), ["new", "old2", "new", "old1"])
        XCTAssertEqual(plan.map(\.date), [now, slot(6), slot(12), slot(18)])
        XCTAssertEqual(plan.map(\.isReplay), [false, true, false, true])
        XCTAssertTrue(plan.allSatisfy { $0.hasPlus && $0.mine?.id == "mine" })
        // Two photos are enough, and the newest one has its whole day first.
        state.photos = [photo("new", mine: false, hoursAgo: 20), photo("old1", mine: false, hoursAgo: 90)]
        plan = state.widgetPlan(from: now)
        XCTAssertEqual(plan.map(\.theirs?.id), ["new", "new", "old1", "new"])
        XCTAssertEqual(plan.map(\.date), [now, slot(12), slot(18), slot(24)])
        // Plus runs out on the way.
        state.myPlusUntil = slot(19)
        XCTAssertEqual(state.widgetPlan(from: now).map(\.theirs?.id), ["new", "new", "old1", "new"])
        XCTAssertEqual(state.widgetPlan(from: now).last, WidgetMoment(date: slot(19), theirs: state.photos[0], mine: nil, hasPlus: false))
    }

    func testMyPhotoLeavesTheWidgetWithThePartner() {
        XCTAssertEqual(AppState(couple: couple(), photos: [photo("mine", mine: true, hoursAgo: 1)]).widgetPlan(from: now)[0].mine?.id, "mine")
        XCTAssertNil(AppState(couple: couple(.ended), photos: [photo("mine", mine: true, hoursAgo: 1)]).widgetPlan(from: now)[0].mine)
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
        XCTAssertEqual(words.stamp(now.addingTimeInterval(-6 * 86400), zone: madrid), "Fri 4:41 PM")
        XCTAssertEqual(words.stamp(now.addingTimeInterval(-7 * 86400), zone: madrid), "Dec 17", "a weekday would mean today")
        XCTAssertEqual(words.stamp(now.addingTimeInterval(-299 * 86400), zone: madrid), "Feb 28")
        XCTAssertEqual(words.stamp(now.addingTimeInterval(-300 * 86400), zone: madrid), "Feb 27, 2026")
        for (hour, day) in [(5, false), (6, true), (17, true), (18, false)] {
            let time = TimeWords(now: Date(timeIntervalSince1970: Double(hour) * 3600), here: words.here)
            XCTAssertEqual(time.isDay(in: "GMT"), day, "\(hour)")
        }
        XCTAssertTrue(words.isDay(in: chicago))
        XCTAssertFalse(words.isDay(in: "Asia/Tokyo"))
    }

    // MARK: Same hour

    /// A photo sent at a UTC time, in a place.
    private func sent(_ id: String, _ time: String, _ zone: String, mine: Bool, check: PhotoCheck = .clear) -> Photo {
        var photo = photo(id, mine: mine, hoursAgo: 0)
        photo.sentAt = ISO8601DateFormatter().date(from: time)!
        photo.zone = zone
        photo.check = check
        return photo
    }

    func testSameHourPairsPhotosOnTheirOwnClocks() {
        // 8:05 in Madrid and 8:20 in Chicago, seven hours and 15 minutes later.
        let hers = sent("hers", "2026-12-22T07:05:00Z", madrid, mine: false), his = sent("his", "2026-12-22T14:20:00Z", chicago, mine: true)
        var state = AppState(couple: couple(), photos: [hers, his, sent("lunch", "2026-12-22T18:00:00Z", chicago, mine: true)])
        let pair = state.hourPairs(at: now)
        XCTAssertEqual(pair.map(\.id), ["hers"])
        XCTAssertEqual(pair.first?.mine.id, "his")
        XCTAssertEqual(pair.first?.hour, 8)
        XCTAssertEqual(pair.first?.apart, 7.25 * 3600)
        // Sent at the same moment, but 7 hours apart on the clock.
        state.photos = [hers, sent("now", "2026-12-22T07:05:00Z", chicago, mine: true)]
        XCTAssertTrue(state.hourPairs(at: now).isEmpty)
        // The same hour on another day.
        state.photos = [hers, sent("later", "2026-12-23T14:20:00Z", chicago, mine: true)]
        XCTAssertTrue(state.hourPairs(at: now).isEmpty)
    }

    func testSameHourAcrossMidnightAndAtTheLimit() {
        func hour(_ a: String, _ b: String) -> Int? {
            AppState(couple: couple(), photos: [sent("a", a, "GMT", mine: false), sent("b", b, "GMT", mine: true)]).hourPairs(at: now).first?.hour
        }
        XCTAssertEqual(hour("2026-12-22T23:50:00Z", "2026-12-23T00:10:00Z"), 0)
        XCTAssertEqual(hour("2026-12-23T00:10:00Z", "2026-12-22T23:50:00Z"), 0)
        XCTAssertEqual(hour("2026-12-22T08:00:00Z", "2026-12-22T08:45:00Z"), 8)
        XCTAssertNil(hour("2026-12-22T08:00:00Z", "2026-12-22T08:46:00Z"))
        XCTAssertEqual(hour("2026-12-22T22:55:00Z", "2026-12-22T23:20:00Z"), 23)
        XCTAssertEqual(hour("2026-12-22T23:30:00Z", "2026-12-23T00:15:00Z"), 0)
        XCTAssertEqual(hour("2026-12-22T08:10:00Z", "2026-12-22T08:55:00Z"), 9, "halfway is 8:32")
        XCTAssertEqual(hour("2026-12-22T08:29:00Z", "2026-12-22T08:29:00Z"), 8)
        XCTAssertEqual(hour("2026-12-22T08:30:00Z", "2026-12-22T08:30:00Z"), 9)
        XCTAssertNil(hour("2026-12-22T08:00:00Z", "2026-12-23T08:00:00Z"), "a whole day apart")
    }

    func testSameHourUsesEachPhotoOnceAndTheClosest() {
        let state = AppState(couple: couple(), photos: [
            sent("t1", "2026-12-22T08:00:00Z", "GMT", mine: false), sent("t2", "2026-12-22T08:30:00Z", "GMT", mine: false),
            sent("m1", "2026-12-22T08:05:00Z", "GMT", mine: true), sent("m2", "2026-12-22T08:28:00Z", "GMT", mine: true),
        ])
        XCTAssertEqual(state.hourPairs(at: now).map { $0.theirs.id + $0.mine.id }, ["t2m2", "t1m1"])
    }

    func testSameHourLeavesOutCoveredClosedAndEarlierPhotos() {
        let his = sent("his", "2026-12-22T08:00:00Z", "GMT", mine: true)
        for check in [PhotoCheck.covered, .waiting] {
            XCTAssertTrue(AppState(couple: couple(), photos: [his, sent("hers", "2026-12-22T08:00:00Z", "GMT", mine: false, check: check)]).hourPairs(at: now).isEmpty)
        }
        var earlier = sent("ex", "2026-12-22T08:00:00Z", "GMT", mine: false)
        earlier.space = "another"
        XCTAssertTrue(AppState(couple: couple(), photos: [his, earlier]).hourPairs(at: now).isEmpty)
        // Free opens the newest 20, and only those are paired. Plus pairs the rest.
        let newer = (0..<20).map { photo("n\($0)", mine: true, hoursAgo: Double($0) * 0.01) }
        var state = AppState(couple: couple(), photos: newer + [his, sent("hers", "2026-12-22T08:00:00Z", "GMT", mine: false)])
        XCTAssertTrue(state.hourPairs(at: now).isEmpty)
        state.myPlusUntil = now.addingTimeInterval(3600)
        XCTAssertEqual(state.hourPairs(at: now).map(\.id), ["hers"])
    }

    func testHourWords() {
        let here = TimeZone(identifier: chicago)!
        XCTAssertEqual(TimeWords(now: now, here: here, locale: Locale(identifier: "en_US")).hour(20), "8 PM")
        XCTAssertEqual(TimeWords(now: now, here: here, locale: Locale(identifier: "en_US")).hour(0), "12 AM")
        XCTAssertTrue(TimeWords(now: now, here: here, locale: Locale(identifier: "de_DE")).hour(20).hasPrefix("20"))
        for place in ["en_GB", "it_IT", "es_ES", "ja_JP", "fr_FR", "ko_KR", "zh_Hant_TW", "pt_BR", "es_MX"] {
            XCTAssertFalse(TimeWords(now: now, here: here, locale: Locale(identifier: place)).hour(8).allSatisfy(\.isNumber), place)
        }
    }

    func testClockChangesMidnightAndTravel() {
        func at(_ text: String) -> Date { ISO8601DateFormatter().date(from: text)! }
        func words(_ now: String, _ here: String) -> TimeWords { TimeWords(now: at(now), here: TimeZone(identifier: here)!, locale: Locale(identifier: "en_US")) }
        // Clocks go forward in Madrid at 1:00 UTC on March 28, 2027.
        XCTAssertEqual(words("2027-03-28T00:59:00Z", chicago).clock(in: madrid), "1:59 AM")
        XCTAssertEqual(words("2027-03-28T01:00:00Z", chicago).clock(in: madrid), "3:00 AM")
        // Two minutes ago, but yesterday on the sender's clock.
        XCTAssertEqual(words("2026-12-31T23:01:00Z", chicago).stamp(at("2026-12-31T22:59:00Z"), zone: madrid), "Thu 11:59 PM")
        XCTAssertEqual(words("2028-02-29T12:00:00Z", madrid).stamp(at("2028-02-01T12:00:00Z"), zone: madrid), "Feb 1")
        // A phone whose clock is behind never shows a photo from the future oddly.
        XCTAssertEqual(words("2026-12-24T10:00:00Z", madrid).stamp(at("2026-12-24T10:05:00Z"), zone: madrid), "11:05 AM")
        XCTAssertEqual(words("2026-12-24T10:00:00Z", madrid).stampThere(at("2026-12-24T09:00:00Z"), zone: "Not/AZone"), "10:00 AM")
    }

    func testDaysTogether() {
        func at(_ text: String) -> Date { ISO8601DateFormatter().date(from: text)! }
        func days(_ since: String, _ now: String, _ zone: String) -> Int? { Together.days(since: since, now: at(now), in: TimeZone(identifier: zone)!) }
        XCTAssertEqual(days("2024-02-14", "2024-02-14T12:00:00Z", "GMT"), 0)
        XCTAssertEqual(days("2024-02-14", "2025-02-14T12:00:00Z", "GMT"), 366, "a leap year")
        // Midnight counts, not 24 hours, and on each person's own calendar.
        XCTAssertEqual(days("2024-02-14", "2024-02-15T03:00:00Z", chicago), 0)
        XCTAssertEqual(days("2024-02-14", "2024-02-15T03:00:00Z", madrid), 1)
        // Clock changes don't add or lose a day.
        XCTAssertEqual(days("2026-03-07", "2026-03-09T05:30:00Z", chicago), 2)
        XCTAssertEqual(days("2024-02-15", "2024-02-14T12:00:00Z", chicago), 0, "already tomorrow for the other person")
        XCTAssertNil(days("2023-02-29", "2024-02-14T12:00:00Z", "GMT"))
        for zone in ["Pacific/Kiritimati", "Pacific/Pago_Pago", madrid] {
            let zone = TimeZone(identifier: zone)!
            XCTAssertEqual(Together.text(Together.date("2024-02-29", in: zone)!, in: zone), "2024-02-29")
        }
        XCTAssertEqual(Together.date("2024-02-29", in: TimeZone(identifier: "GMT")!), at("2024-02-29T12:00:00Z"))
    }

    func testOtherCalendarsAndClocks() {
        let german = TimeWords(now: now, here: TimeZone(identifier: chicago)!, locale: Locale(identifier: "de_DE"))
        XCTAssertEqual(german.clock(in: madrid), "16:41")
        let thai = TimeWords(now: now, here: TimeZone(identifier: chicago)!, locale: Locale(identifier: "th_TH@calendar=buddhist"))
        XCTAssertFalse(thai.stamp(now.addingTimeInterval(-20 * 86400), zone: madrid).isEmpty)
        XCTAssertTrue(thai.isDay(in: chicago))
    }

    func testStateSurvivesSaving() throws {
        var state = AppState(couple: couple(), photos: [photo("a", mine: false, hoursAgo: 1)])
        state.blockPartner(at: now)
        XCTAssertEqual(try JSONDecoder().decode(AppState.self, from: JSONEncoder().encode(state)), state)
    }

    func testEveryMonthIsComplete() {
        let all = Monthly.sets + Monthly.later
        XCTAssertEqual(Set(all.map(\.frame)).count, all.count)
        XCTAssertEqual(Set(all.map(\.title)).count, all.count)
        let ideas = all.flatMap(\.ideas)
        XCTAssertEqual(Set(ideas).count, ideas.count, "no idea comes twice")
        for set in all { XCTAssertEqual(set.ideas.count, 10) }
    }

    func testTheNextTwoMonthsAreReady() { XCTAssertGreaterThanOrEqual(Monthly.later.count, 2) }

    func testAFrameFromANewerVersionIsHarmless() {
        var state = AppState(couple: couple())
        var one = arrived("a", .guest); one.frame = "fromTheFuture"
        _ = state.merge(CloudChanges(photos: [one]))
        XCTAssertEqual(state.photos[0].frame, "fromTheFuture")
        XCTAssertNil(Monthly.set(named: state.photos[0].frame!))
    }

    /// In the Clear and Tinted Home Screen looks, iOS turns every picture without this mark into a white block.
    func testEveryWidgetPictureKeepsItsColors() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: root.appendingPathComponent("Shared/WidgetViews.swift"), encoding: .utf8)
        let pictures = source.split(separator: "\n").filter { $0.contains("Image(uiImage:") }
        XCTAssertEqual(pictures.count, 2)
        for line in pictures { XCTAssertTrue(line.contains(".widgetAccentedRenderingMode(.fullColor)"), String(line)) }
        XCTAssertFalse(source.contains("LinearGradient."), "a painted shade turns white and hides the words")
    }
}
