import Foundation

/// A heart as it arrives from iCloud. Only the person who received a photo can put one on it.
struct ArrivedHeart: Equatable, Sendable {
    var photo: String
    /// Who gave it.
    var side: Side
    /// Nil once it was taken back.
    var at: Date?
}

extension AppState {
    /// A heart goes on a photo from the current partner. Photos from someone before keep theirs, but it can't change.
    func canHeart(_ photo: Photo) -> Bool {
        !photo.fromMe && couple?.stage == .together && photo.space == couple?.space && (photo.check == .clear || photo.check == .uncovered)
    }

    /// Puts a heart on a photo, or takes it back. It waits on this phone until iCloud has it.
    mutating func toggleHeart(_ id: String, at now: Date) {
        guard let index = photos.firstIndex(where: { $0.id == id }), canHeart(photos[index]) else { return }
        photos[index].heartedAt = photos[index].heartedAt == nil ? now : nil
        photos[index].heartIsWaiting = true
    }

    var heartsToSend: [Photo] {
        guard let couple, couple.stage == .together else { return [] }
        return photos.filter { $0.heartIsWaiting == true && $0.space == couple.space }
    }

    /// The newest of our photos with a heart nobody here has looked at yet.
    var newHeart: Photo? {
        guard let couple else { return nil }
        return album.first { $0.fromMe && $0.heartIsNew == true && $0.space == couple.space }
    }

    /// Looking at one heart is enough: the others show on their photos.
    mutating func heartsWereSeen() {
        for index in photos.indices where photos[index].heartIsNew == true { photos[index].heartIsNew = nil }
    }

    /// `known` are the photos this phone had before. On a new phone old hearts arrive together with their photos, and aren't news.
    mutating func merge(_ hearts: [ArrivedHeart], for couple: Couple, known: Set<String>) {
        for heart in hearts {
            guard let index = photos.firstIndex(where: { $0.id == heart.photo && $0.space == couple.space }),
                  photos[index].fromMe == (heart.side != couple.side),
                  // Changed here since. That goes to iCloud next and counts.
                  photos[index].heartIsWaiting != true else { continue }
            if photos[index].fromMe {
                if heart.at == nil { photos[index].heartIsNew = nil } else if photos[index].heartedAt == nil, known.contains(heart.photo) { photos[index].heartIsNew = true }
            }
            photos[index].heartedAt = heart.at
        }
    }
}
