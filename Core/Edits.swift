import Foundation

// What changes on this phone when someone does something in the app. AppModel calls these and then syncs.

extension AppState {
    /// A new space with nobody else in it yet.
    mutating func startInviting(_ space: NewSpace, me: Person) {
        stopSharing()
        couple = Couple(space: space.space, spaceOwner: space.spaceOwner, side: .host, stage: .inviting, me: me, inviteURL: space.inviteURL)
        myName = me.name
    }

    mutating func join(_ space: SpaceToClose, from: String, fromID: String?, me: Person) {
        // Someone who had already taken a first photo for their own invite sends it here instead.
        let early = couple?.stage == .inviting ? photos.filter { $0.fromMe && $0.space == couple?.space } : []
        stopSharing()
        couple = Couple(space: space.space, spaceOwner: space.spaceOwner, side: .guest, stage: .together, me: me,
                        partner: Person(name: from, zone: me.zone), partnerID: fromID)
        faces = Faces(me: .woman, partner: .man)
        myName = me.name
        for photo in early {
            var moved = photo
            moved.space = space.space
            moved.delivered = false
            photos.removeAll { $0.id == photo.id }
            photos.append(moved)
        }
    }

    /// Sharing that was found in iCloud, set up on another device or before a reinstall.
    mutating func pickUp(_ found: Couple, blocked list: [BlockedPerson]) {
        couple = found
        myName = found.me.name
        // They were already sharing before this phone, so the offer doesn't open by itself again.
        hasSeenOffer = true
        if found.side == .guest { faces = Faces(me: .woman, partner: .man) }
        if blocked.isEmpty { blocked = list }
    }

    /// Changes to ourselves that the partner's phone needs to hear about.
    private mutating func changeMe(_ edit: (inout Person) -> Void) {
        guard couple != nil else { return }
        let before = couple?.me
        edit(&couple!.me)
        if couple?.me != before { personNeedsSaving = true }
    }

    mutating func rename(_ name: String) {
        let name = tidy(name, limit: Limits.name)
        guard !name.isEmpty else { return }
        changeMe { $0.name = name }
        myName = name
    }

    mutating func moveClock(to zone: String) { changeMe { $0.zone = zone } }

    mutating func setMyPlus(until: Date?) {
        myPlusUntil = until
        changeMe { $0.plusUntil = until }
    }

    /// A photo taken here, waiting to be sent. A frame is part of Plus.
    mutating func addMine(_ id: String, words: String, frame: String?, at now: Date, zone: String) {
        guard let couple, couple.stage != .ended else { return }
        photos.append(Photo(id: id, space: couple.space, fromMe: true, name: couple.me.name, words: tidy(words, limit: Limits.words),
                            sentAt: now, zone: zone, delivered: false, frame: hasPlus(at: now) ? frame : nil))
    }

    mutating func uncover(_ id: String) {
        if let index = photos.firstIndex(where: { $0.id == id }) { photos[index].check = .uncovered }
    }

    /// What someone who taps an invite sees first.
    enum Welcome: Equatable { case join, ownLink, alreadyHere, alreadySharing, blocked(BlockedPerson) }

    func welcome(space: String, from id: String?, isMine: Bool) -> Welcome {
        if isMine { return .ownLink }
        if let id, let person = blocked.first(where: { $0.id == id }) { return .blocked(person) }
        if space == couple?.space { return .alreadyHere }
        return couple?.stage == .together ? .alreadySharing : .join
    }

    /// Our own rating question comes after the 10th photo sent and the 100th, once each.
    func isRatingDue(askedAt: Int) -> Bool {
        let sent = photos.filter(\.fromMe).count
        return [10, 100].contains(sent) && askedAt != sent
    }

    /// Under the photo on the main screen while there is no signal.
    var waitingNote: String? {
        let waiting = waitingToSend.count
        if waiting == 0 { return heartsToSend.contains { $0.heartedAt != nil } ? local("Your heart is waiting for a signal. It sends itself.") : nil }
        return waiting == 1 ? local("Your photo is waiting for a signal. It sends itself.") : local("\(waiting) photos are waiting for a signal. They send themselves.")
    }

    /// Deleting a photo of the current couple takes it off both phones.
    func isOnBothPhones(_ photo: Photo) -> Bool { photo.space == couple?.space && couple?.stage != .ended }
}
