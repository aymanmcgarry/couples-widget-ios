import Foundation

/// A photo as it arrives from iCloud, before it is saved on this phone.
struct ArrivedPhoto: Equatable, Sendable {
    var id: String
    var side: Side
    var words: String
    var sentAt: Date
    var zone: String
    /// Where iCloud put the downloaded picture. Nil if the picture couldn't be read.
    var file: URL?
    var frame: String?
}

/// Everything that changed in the shared space since the last look.
struct CloudChanges: Sendable {
    var people: [Side: Person] = [:]
    var photos: [ArrivedPhoto] = []
    /// Photos someone chose to delete from both phones.
    var removed: [String] = []
    var hearts: [ArrivedHeart] = []
    /// Set if the "together since" date was changed or removed.
    var since: ArrivedSince?
    var partnerID: String?
    /// The host's list says the other person is no longer in the space.
    var partnerIsGone = false
    /// The space no longer exists for this phone.
    var spaceIsGone = false
    var bookmark: Data?
}

struct MergeResult: Equatable, Sendable {
    /// Photos to copy onto this phone.
    var toSave: [ArrivedPhoto] = []
    /// Photos to delete from this phone.
    var toDelete: [String] = []
    var partnerJoined = false
    var ended = false
    /// The person who joined was blocked before. Sharing has already been stopped.
    var refused = false
}

extension AppState {
    /// Folds iCloud's changes into this phone's state.
    /// Safe to run twice with the same changes, because the app and the widget may both fetch them.
    mutating func merge(_ changes: CloudChanges) -> MergeResult {
        var result = MergeResult()
        guard var couple, couple.stage != .ended else { return result }

        if changes.spaceIsGone {
            couple.stage = .ended
            self.couple = couple
            result.ended = true
            return result
        }

        if let id = changes.partnerID { couple.partnerID = id }
        if isBlocked(couple.partnerID) {
            self.couple = couple
            stopSharing()
            result.refused = true
            return result
        }

        if let person = changes.people[couple.side.other] {
            if person.hasLeft {
                // The goodbye carries no name, so keep the one we have.
                couple.partner?.hasLeft = true
            } else {
                couple.partner = person
            }
            if couple.stage == .inviting, !person.hasLeft {
                couple.stage = .together
                couple.inviteURL = nil
                result.partnerJoined = true
            }
        }

        let removed = Set(changes.removed)
        let known = Set(photos.map(\.id))
        for arrived in changes.photos.sorted(by: { $0.sentAt < $1.sentAt }) {
            guard !known.contains(arrived.id), !removed.contains(arrived.id),
                  !toRemove.contains(arrived.id), arrived.file != nil else { continue }
            let fromMe = arrived.side == couple.side
            photos.append(Photo(
                id: arrived.id, space: couple.space, fromMe: fromMe,
                name: (fromMe ? couple.me.name : couple.partner?.name) ?? "",
                words: tidy(arrived.words, limit: Limits.words),
                sentAt: arrived.sentAt, zone: arrived.zone,
                check: fromMe ? .clear : .waiting,
                frame: arrived.frame.map { String($0.prefix(40)) }
            ))
            result.toSave.append(arrived)
            if !fromMe, arrived.sentAt > couple.me.seenThrough ?? .distantPast {
                couple.me.seenThrough = arrived.sentAt
                personNeedsSaving = true
            }
        }

        // Whatever iCloud has last counts, so both phones end up with the same date.
        if let since = changes.since, couple.sinceIsWaiting != true {
            couple.since = since.day.flatMap { Together.date($0, in: .current) == nil ? nil : $0 }
        }
        merge(changes.hearts, for: couple, known: known)

        result.toDelete = photos.filter { removed.contains($0.id) }.map(\.id)
        photos.removeAll { removed.contains($0.id) }

        if couple.stage == .together, changes.partnerIsGone || couple.partner?.hasLeft == true {
            couple.stage = .ended
            result.ended = true
            // The host's space has no more use, so everything in it is deleted from iCloud.
            if couple.side == .host { toClose.append(SpaceToClose(space: couple.space, spaceOwner: couple.spaceOwner, side: .host)) }
        }
        self.couple = couple
        if let bookmark = changes.bookmark { self.bookmark = bookmark }
        return result
    }
}
