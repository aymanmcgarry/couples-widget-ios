import Foundation

enum Limits {
    static let words = 30
    static let name = 20
    /// Free opens this many of the newest photos. Older ones stay on the phone.
    static let freePhotos = 20
    /// Each person's newest photos kept in iCloud, for a second device or a new phone.
    static let keptInCloud = 20
    /// Two clock times this many minutes apart still count as the same hour.
    static let sameHour = 45
    /// Same-hour pairs are looked for among this many of the newest photos, so a large album stays quick.
    static let pairedPhotos = 400
    static let replayAfter: TimeInterval = 24 * 3600
    static let replayStep: TimeInterval = 6 * 3600
}

/// Trims spaces and line breaks and cuts to a number of visible letters.
func tidy(_ text: String, limit: Int) -> String {
    let oneLine = text.components(separatedBy: .newlines).joined(separator: " ")
    return String(oneLine.trimmingCharacters(in: .whitespaces).prefix(limit))
}

extension AppState {
    // MARK: Plus

    /// Plus is on if either person's payment is still running.
    /// Once sharing ends, only the buyer keeps it.
    func hasPlus(at now: Date) -> Bool {
        if let mine = myPlusUntil, mine > now { return true }
        guard let couple, couple.stage == .together, let theirs = couple.partner?.plusUntil else { return false }
        return theirs > now
    }

    /// Whether the offer may open by itself. True once photos have gone both ways: theirs is here to see and one of ours has arrived.
    /// Never once it has been seen, and never while either person pays.
    func isOfferDue(at now: Date) -> Bool {
        guard !hasSeenOffer, !isBarred, !hasPlus(at: now), let couple, couple.stage == .together else { return false }
        let ours = photos.filter { $0.space == couple.space }
        return ours.contains { $0.fromMe && $0.delivered } && ours.contains { !$0.fromMe && ($0.check == .clear || $0.check == .uncovered) }
    }

    // MARK: Photos

    /// All photos, newest first.
    var album: [Photo] {
        photos.sorted { $0.sentAt == $1.sentAt ? $0.id > $1.id : $0.sentAt > $1.sentAt }
    }

    func openPhotos(at now: Date) -> [Photo] {
        hasPlus(at: now) ? album : Array(album.prefix(Limits.freePhotos))
    }

    func olderPhotoCount(at now: Date) -> Int {
        album.count - openPhotos(at: now).count
    }

    /// The newest photo from the current partner, covered or not.
    var latestFromPartner: Photo? {
        guard let couple else { return nil }
        return album.first { !$0.fromMe && $0.space == couple.space }
    }

    var latestFromMe: Photo? {
        guard let couple else { return nil }
        return album.first { $0.fromMe && $0.space == couple.space }
    }

    var waitingToSend: [Photo] {
        guard let couple, couple.stage != .ended else { return [] }
        return album.reversed().filter { $0.fromMe && !$0.delivered && $0.space == couple.space }
    }

    // MARK: iCloud housekeeping

    /// Own photos to clear from iCloud: not among the newest, and already saved on the partner's phone.
    /// Clearing never touches the copies on either phone.
    func photosToClear() -> [String] {
        guard let couple, couple.stage == .together, let seen = couple.partner?.seenThrough else { return [] }
        return album
            .filter { $0.fromMe && $0.space == couple.space && $0.delivered && $0.inCloud }
            .dropFirst(Limits.keptInCloud)
            .filter { $0.sentAt <= seen }
            .map(\.id)
    }

    // MARK: Safety

    func isBlocked(_ id: String?) -> Bool {
        guard let id else { return false }
        return blocked.contains { $0.id == id }
    }

    /// Ends sharing on this phone at once. iCloud is told as soon as there is a connection.
    mutating func stopSharing() {
        guard let couple else { return }
        if couple.stage != .ended {
            toClose.append(SpaceToClose(space: couple.space, spaceOwner: couple.spaceOwner, side: couple.side))
        }
        // Photos that were still waiting to be sent stay on this phone.
        self.couple = nil
        bookmark = nil
        toRemove = []
        personNeedsSaving = false
    }

    mutating func blockPartner(at now: Date) {
        if let couple, let id = couple.partnerID, !isBlocked(id) {
            blocked.append(BlockedPerson(id: id, name: couple.partner?.name ?? local("Your person"), date: now))
        }
        stopSharing()
    }

    /// Empties the album. Photos shared with the current partner come off both phones, as when deleting one.
    mutating func removeAllPhotos() {
        toRemove += photos.filter { $0.space == couple?.space && $0.delivered }.map(\.id)
        photos = []
    }

    mutating func removePhoto(_ id: String) {
        guard let photo = photos.first(where: { $0.id == id }) else { return }
        photos.removeAll { $0.id == id }
        if photo.space == couple?.space, photo.delivered { toRemove.append(id) }
    }
}
