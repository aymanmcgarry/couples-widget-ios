import Foundation

/// The two seats in a shared space. The host sent the invite and owns the iCloud space.
enum Side: String, Codable, Sendable {
    case host, guest

    static let both: [Side] = [.host, .guest]

    var other: Side { self == .host ? .guest : .host }
}

// Everything below is saved on the phone. A new field must be optional: a required one makes older files unreadable,
// and the couple or its photos would be gone after an update. Tests/CoreTests/Saved holds a file from every version.

struct Person: Codable, Equatable, Sendable {
    var name: String
    /// Time zone identifier, such as "America/Chicago".
    var zone: String
    /// Set by whoever bought Plus. Covers both people until this date.
    var plusUntil: Date?
    /// The send time of the newest photo this person's phone has saved.
    /// The sender uses it to know which photos are safe to clear from iCloud.
    var seenThrough: Date?
    var hasLeft = false
    /// Which `Format` this person's app writes to iCloud. Missing means the first one. Check it before sending something older apps can't read.
    var format: Int?
}

/// Whether a received photo may be shown. Own photos are always `clear`.
enum PhotoCheck: String, Codable, Sendable {
    /// Checked, or the person has Apple's sensitive photo warning turned off.
    case clear
    /// Downloaded by the widget, which can't run the check. The app checks it next time it runs.
    case waiting
    /// Flagged on this phone. Covered until the person chooses to see it.
    case covered
    /// Flagged, and the person chose to see it in the app. Still never on a widget.
    case uncovered
}

struct Photo: Codable, Identifiable, Equatable, Sendable {
    var id: String
    /// The shared space it was sent in, so photos from an earlier partner never reach the widget.
    var space: String
    var fromMe: Bool
    var name: String
    var words: String
    var sentAt: Date
    var zone: String
    var check: PhotoCheck = .clear
    /// Own photos only: false until iCloud has it.
    var delivered = true
    /// Own photos only: true while the copy in iCloud still exists.
    var inCloud = true
    /// A `MonthlySet.frame` name. Kept as text, because a newer version may send one this version doesn't know.
    var frame: String?
    /// When the person who received this photo put a heart on it. Nil without one.
    var heartedAt: Date?
    /// Received photos only: our heart, or taking it back, hasn't reached iCloud yet.
    var heartIsWaiting: Bool?
    /// Own photos only: their heart is here and hasn't been looked at.
    var heartIsNew: Bool?
}

struct Couple: Codable, Equatable, Sendable {
    enum Stage: String, Codable, Sendable {
        /// The invite is made and nobody has joined.
        case inviting
        case together
        /// The other person stopped sharing. Looks the same if they blocked.
        case ended
    }

    var space: String
    /// iCloud's name for the owner of the space. The host's own space uses CloudKit's default owner name.
    var spaceOwner: String
    var side: Side
    var stage: Stage
    var me: Person
    var partner: Person?
    /// iCloud's ID for the partner in this app. Used only for blocking and reports.
    var partnerID: String?
    var inviteURL: URL?
    /// "Together since", as "2024-02-14". See `Together`.
    var since: String?
    /// Set or removed here, and iCloud doesn't have it yet.
    var sinceIsWaiting: Bool?
}

struct BlockedPerson: Codable, Equatable, Identifiable, Sendable {
    var id: String
    var name: String
    var date: Date
}

/// A shared space this phone still has to leave or delete in iCloud.
struct SpaceToClose: Codable, Equatable, Sendable {
    var space: String
    var spaceOwner: String
    var side: Side
}

/// The two faces drawn at the top of the app. Left is always the person whose name is on the left.
struct Faces: Codable, Equatable, Sendable {
    enum Face: String, Codable, CaseIterable, Sendable { case man, woman }

    var me: Face = .man
    var partner: Face = .woman
}

/// The numbers of the saved file and of what goes to iCloud. Raise one when its meaning changes, and add the step to `AppState.migrated`.
/// iCloud rule: only add, never rename or reuse. Two people can be on different versions, and Production can't take a field back.
enum Format {
    static let saved = 1
    static let cloud = 1
}

/// Everything the app and the widget remember, saved as one file both can read.
struct AppState: Codable, Equatable, Sendable {
    var version = Format.saved
    var couple: Couple?
    var photos: [Photo] = []
    var blocked: [BlockedPerson] = []
    var toClose: [SpaceToClose] = []
    /// Photos the person deleted whose deletion hasn't reached iCloud yet.
    var toRemove: [String] = []
    /// iCloud's bookmark for what this phone has already downloaded.
    var bookmark: Data?
    var myPlusUntil: Date?
    var replay = true
    var faces = Faces()
    var personNeedsSaving = false
    var lastSync: Date?
    var hasSeenWidgetGuide = false
    /// The offer has been on screen with its prices, whether it opened by itself or by a tap. It never opens by itself again.
    var hasSeenOffer = false
    var isBarred = false
    /// Remembered so the name is asked only once, even with a new partner.
    var myName = ""
}

extension AppState {
    /// Reads files saved by any version, and keeps whatever parts of a damaged one still make sense.
    init(from decoder: any Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T { (try? box.decodeIfPresent(T.self, forKey: key)) ?? fallback }
        self.init()
        version = read(.version, 0)
        couple = read(.couple, nil)
        photos = read(.photos, [Kept<Photo>]()).compactMap(\.value)
        blocked = read(.blocked, [Kept<BlockedPerson>]()).compactMap(\.value)
        toClose = read(.toClose, [Kept<SpaceToClose>]()).compactMap(\.value)
        toRemove = read(.toRemove, [])
        bookmark = read(.bookmark, nil)
        myPlusUntil = read(.myPlusUntil, nil)
        replay = read(.replay, true)
        faces = read(.faces, Faces())
        personNeedsSaving = read(.personNeedsSaving, false)
        lastSync = read(.lastSync, nil)
        hasSeenWidgetGuide = read(.hasSeenWidgetGuide, false)
        hasSeenOffer = read(.hasSeenOffer, false)
        isBarred = read(.isBarred, false)
        myName = read(.myName, "")
    }

    /// Brings a file from another version up to date.
    func migrated() -> AppState {
        guard version != Format.saved else { return self }
        var state = self
        state.version = Format.saved
        // Look through iCloud from the start: an older version skipped anything it didn't know. Photos already here are not added twice.
        state.bookmark = nil
        // Tells the partner's phone which version is here now.
        state.personNeedsSaving = state.couple != nil
        return state
    }

    /// One item of a list. An unreadable one is skipped instead of losing the whole list.
    private struct Kept<Value: Decodable>: Decodable {
        var value: Value?
        init(from decoder: any Decoder) throws { value = try? Value(from: decoder) }
    }
}
