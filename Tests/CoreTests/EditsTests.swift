import XCTest
@testable import SillCore

/// What each action changes on this phone, and what the widgets and the price page say.
final class EditsTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_798_126_860) // Dec 24, 2026: 9:41 AM in Chicago, 4:41 PM in Madrid
    let chicago = "America/Chicago", madrid = "Europe/Madrid"

    private func couple(_ stage: Couple.Stage = .together, side: Side = .host) -> Couple {
        Couple(space: "s", spaceOwner: "o", side: side, stage: stage, me: Person(name: "Leo", zone: chicago), partner: stage == .inviting ? nil : Person(name: "Maya", zone: madrid), partnerID: "maya-id")
    }
    private func photo(_ id: String, mine: Bool, words: String = "hi", hoursAgo: Double = 1) -> Photo {
        Photo(id: id, space: "s", fromMe: mine, name: mine ? "Leo" : "Maya", words: words, sentAt: now.addingTimeInterval(-hoursAgo * 3600), zone: mine ? chicago : madrid)
    }
    private var times: TimeWords { TimeWords(now: now, here: TimeZone(identifier: chicago)!, locale: Locale(identifier: "en_US")) }

    // MARK: Prices

    func testEachPlanSaysItsOwnPriceAndPeriod() {
        XCTAssertEqual(PlusPlan.yearly.button("$14.99"), "Subscribe for $14.99 a year")
        XCTAssertEqual(PlusPlan.monthly.button("$1.99"), "Subscribe for $1.99 a month")
        XCTAssertEqual(PlusPlan.yearly.renewal("$14.99"), "$14.99 every year until you cancel in your Apple subscriptions. One payment covers both people.")
        XCTAssertEqual(PlusPlan.monthly.renewal("$1.99"), "$1.99 every month until you cancel in your Apple subscriptions. One payment covers both people.")
        XCTAssertEqual(PlusPlan.yearly.period, "a year, for both")
        XCTAssertEqual(PlusPlan.monthly.period, "a month, for both")
        XCTAssertEqual(PlusPlan.allCases.map(\.rawValue), ["sill.plus.yearly", "sill.plus.monthly"], "Apple's product names")
    }

    // MARK: Widgets

    func testSideBySideNeedsPlus() {
        let theirs = photo("t", mine: false, words: "miss you"), mine = photo("m", mine: true, hoursAgo: 2)
        let alone = [WidgetPicture(photo: theirs, words: "miss you", detail: "3:41 PM there")]
        for size in [WidgetSize.small, .medium, .large] {
            XCTAssertEqual(WidgetMoment(date: now, theirs: theirs, mine: mine, hasPlus: false).pictures(size, partner: "Maya", times: times), alone)
        }
        XCTAssertFalse(alone[0].isRight, "a photo by itself has its words on the left")
        let plus = WidgetMoment(date: now, theirs: theirs, mine: mine, hasPlus: true)
        XCTAssertEqual(plus.pictures(.small, partner: "Maya", times: times), alone)
        XCTAssertEqual(plus.pictures(.large, partner: "Maya", times: times), alone)
        XCTAssertEqual(plus.pictures(.medium, partner: "Maya", times: times), [
            WidgetPicture(photo: mine, words: "You", detail: "7:41 AM"), WidgetPicture(photo: theirs, words: "Maya", detail: "3:41 PM", isRight: true),
        ])
        XCTAssertEqual(WidgetMoment(date: now, theirs: theirs, mine: nil, hasPlus: true).pictures(.medium, partner: "Maya", times: times), alone)
        XCTAssertEqual(WidgetMoment(date: now, theirs: nil, mine: mine, hasPlus: true).pictures(.medium, partner: "Maya", times: times), [])
    }

    func testTheLockScreenWidget() {
        let theirs = photo("t", mine: false, words: "miss you")
        func text(_ plus: Bool, photo: Photo?, zone: String? = "Europe/Madrid", together: Bool = true) -> LockScreenText {
            WidgetMoment(date: now, theirs: photo, mine: nil, hasPlus: plus).lockScreen(partner: "Maya", zone: zone, isTogether: together, times: times)
        }
        XCTAssertEqual(text(false, photo: theirs), .clock(partner: "Maya", time: "4:41 PM"), "their clock, not ours")
        XCTAssertEqual(text(true, photo: theirs), .photo(words: "miss you", partner: "Maya", sentAt: theirs.sentAt))
        XCTAssertEqual(text(true, photo: nil), .clock(partner: "Maya", time: "4:41 PM"))
        XCTAssertEqual(text(false, photo: theirs, zone: nil), .notStarted)
        XCTAssertEqual(text(false, photo: theirs, zone: "Not/AZone"), .notStarted)
        XCTAssertEqual(text(false, photo: nil, together: false), .notStarted)
    }

    // MARK: What the partner has to hear

    func testChangesToMeAreSaved() {
        var state = AppState(couple: couple())
        state.rename("  Leonard\n")
        XCTAssertEqual(state.couple?.me.name, "Leonard")
        XCTAssertEqual(state.myName, "Leonard")
        XCTAssertTrue(state.personNeedsSaving)

        state.personNeedsSaving = false
        state.rename("  ")
        XCTAssertEqual(state.couple?.me.name, "Leonard")
        state.rename("Leonard")
        XCTAssertFalse(state.personNeedsSaving, "nothing new to tell")

        state.moveClock(to: "Asia/Tokyo")
        XCTAssertEqual(state.couple?.me.zone, "Asia/Tokyo")
        XCTAssertTrue(state.personNeedsSaving)

        state.personNeedsSaving = false
        state.setMyPlus(until: now)
        XCTAssertEqual(state.myPlusUntil, now)
        XCTAssertEqual(state.couple?.me.plusUntil, now)
        XCTAssertTrue(state.personNeedsSaving)

        state.personNeedsSaving = false
        state.setMyPlus(until: nil)
        XCTAssertNil(state.couple?.me.plusUntil)
        XCTAssertTrue(state.personNeedsSaving, "the partner's Plus ends too")

        var alone = AppState()
        alone.setMyPlus(until: now)
        XCTAssertEqual(alone.myPlusUntil, now)
        XCTAssertFalse(alone.personNeedsSaving)
        alone.rename(String(repeating: "x", count: 50))
        XCTAssertEqual(alone.myName.count, Limits.name)
    }

    // MARK: Starting and joining

    func testStartingAnInvite() {
        let me = Person(name: "Leo", zone: chicago), link = URL(string: "https://x")!
        var state = AppState(couple: couple(.ended), photos: [photo("old", mine: true)])
        state.bookmark = Data([1])
        state.toRemove = ["x"]
        state.startInviting(NewSpace(space: "new", spaceOwner: "me", inviteURL: link), me: me)
        XCTAssertEqual(state.couple, Couple(space: "new", spaceOwner: "me", side: .host, stage: .inviting, me: me, inviteURL: link))
        XCTAssertEqual(state.myName, "Leo")
        XCTAssertEqual(state.photos.map(\.id), ["old"])
        XCTAssertTrue(state.toClose.isEmpty, "that one had ended already")
        XCTAssertNil(state.bookmark, "it belongs to the old space")
        XCTAssertTrue(state.toRemove.isEmpty)
    }

    func testJoiningTakesAnEarlyPhotoAlong() {
        var ex = photo("ex", mine: true); ex.space = "before"
        var state = AppState(couple: couple(.inviting), photos: [ex, photo("early", mine: true)])
        let me = Person(name: "Maya", zone: madrid)
        state.join(SpaceToClose(space: "theirs", spaceOwner: "leo", side: .guest), from: "Leo", fromID: "leo-id", me: me)
        XCTAssertEqual(state.couple, Couple(space: "theirs", spaceOwner: "leo", side: .guest, stage: .together, me: me, partner: Person(name: "Leo", zone: madrid), partnerID: "leo-id"))
        XCTAssertEqual(state.faces, Faces(me: .woman, partner: .man))
        XCTAssertEqual(state.myName, "Maya")
        XCTAssertEqual(state.waitingToSend.map(\.id), ["early"], "sent to the new partner")
        XCTAssertEqual(state.photos.map(\.id), ["ex", "early"])
        XCTAssertEqual(state.photos[0].space, "before")
        XCTAssertEqual(state.toClose.map(\.space), ["s"])

        var ended = AppState(couple: couple(.ended), photos: [photo("theirs", mine: true)])
        ended.join(SpaceToClose(space: "theirs", spaceOwner: "leo", side: .guest), from: "Leo", fromID: nil, me: me)
        XCTAssertTrue(ended.waitingToSend.isEmpty, "photos for someone else are never sent on")
    }

    func testPickingUpOnANewPhone() {
        let ex = BlockedPerson(id: "x", name: "Ex", date: now)
        var state = AppState()
        state.pickUp(couple(side: .guest), blocked: [ex])
        XCTAssertEqual(state.couple, couple(side: .guest))
        XCTAssertEqual(state.myName, "Leo")
        XCTAssertTrue(state.hasSeenOffer)
        XCTAssertEqual(state.faces, Faces(me: .woman, partner: .man))
        XCTAssertEqual(state.blocked, [ex])
        var host = AppState(blocked: [ex])
        host.pickUp(couple(), blocked: [])
        XCTAssertEqual(host.faces, Faces())
        XCTAssertEqual(host.blocked, [ex], "a block on this phone is never lost")
    }

    func testWhatAnInviteLeadsTo() {
        let ex = BlockedPerson(id: "x", name: "Ex", date: now)
        let state = AppState(couple: couple(), blocked: [ex])
        XCTAssertEqual(state.welcome(space: "s", from: nil, isMine: true), .ownLink)
        XCTAssertEqual(state.welcome(space: "other", from: "x", isMine: false), .blocked(ex))
        XCTAssertEqual(state.welcome(space: "s", from: "maya-id", isMine: false), .alreadyHere)
        XCTAssertEqual(state.welcome(space: "other", from: "new", isMine: false), .alreadySharing)
        XCTAssertEqual(AppState(couple: couple(.inviting)).welcome(space: "other", from: "new", isMine: false), .join)
        XCTAssertEqual(AppState(couple: couple(.ended)).welcome(space: "other", from: nil, isMine: false), .join)
        XCTAssertEqual(AppState().welcome(space: "other", from: "new", isMine: false), .join)
    }

    // MARK: Photos

    func testANewPhotoWaitsToBeSent() {
        var state = AppState(couple: couple())
        state.addMine("a", words: " " + String(repeating: "x", count: 40), frame: "firstLight", at: now, zone: chicago)
        XCTAssertEqual(state.photos, [Photo(id: "a", space: "s", fromMe: true, name: "Leo", words: String(repeating: "x", count: Limits.words), sentAt: now, zone: chicago, delivered: false)])
        state.myPlusUntil = now.addingTimeInterval(60)
        state.addMine("b", words: "", frame: "firstLight", at: now, zone: chicago)
        XCTAssertEqual(state.photos[1].frame, "firstLight")
        var ended = AppState(couple: couple(.ended))
        ended.addMine("c", words: "", frame: nil, at: now, zone: chicago)
        XCTAssertTrue(ended.photos.isEmpty)
    }

    func testUncoveringOne() {
        var state = AppState(couple: couple(), photos: [photo("a", mine: false), photo("b", mine: false)])
        for index in 0...1 { state.photos[index].check = .covered }
        state.uncover("b")
        XCTAssertEqual(state.photos.map(\.check), [.covered, .uncovered])
    }

    func testDeletingTellsWhereItComesOff() {
        XCTAssertTrue(AppState(couple: couple()).isOnBothPhones(photo("a", mine: true)))
        XCTAssertFalse(AppState(couple: couple(.ended)).isOnBothPhones(photo("a", mine: true)))
        XCTAssertFalse(AppState().isOnBothPhones(photo("a", mine: true)))
        var ex = photo("a", mine: true); ex.space = "before"
        XCTAssertFalse(AppState(couple: couple()).isOnBothPhones(ex))
    }

    func testTheRatingQuestionComesTwice() {
        func due(_ sent: Int, askedAt: Int) -> Bool {
            AppState(couple: couple(), photos: [photo("t", mine: false)] + (0..<sent).map { photo("\($0)", mine: true) }).isRatingDue(askedAt: askedAt)
        }
        XCTAssertFalse(due(9, askedAt: 0))
        XCTAssertTrue(due(10, askedAt: 0))
        XCTAssertFalse(due(10, askedAt: 10))
        XCTAssertFalse(due(11, askedAt: 10))
        XCTAssertTrue(due(100, askedAt: 10))
        XCTAssertFalse(due(100, askedAt: 100))
    }

    func testTheNoteWithoutASignal() {
        var state = AppState(couple: couple(), photos: [photo("t", mine: false)])
        XCTAssertNil(state.waitingNote)
        state.toggleHeart("t", at: now)
        XCTAssertEqual(state.waitingNote, "Your heart is waiting for a signal. It sends itself.")
        state.toggleHeart("t", at: now)
        XCTAssertNil(state.waitingNote, "taking one back is quiet")
        state.addMine("a", words: "", frame: nil, at: now, zone: chicago)
        XCTAssertEqual(state.waitingNote, "Your photo is waiting for a signal. It sends itself.")
        state.addMine("b", words: "", frame: nil, at: now, zone: chicago)
        XCTAssertEqual(state.waitingNote, "2 photos are waiting for a signal. They send themselves.")
    }
}
