import Foundation

enum CloudAccount: Sendable { case ready, signedOut, unavailable }

enum CloudProblem: Error, Equatable {
    /// Worth trying again later: no signal, or iCloud is busy.
    case offline
    case signedOut
    case storageFull
    /// The link was already used, or sharing was stopped before they joined.
    case linkUsed
    case spaceGone
    case other(String)
}

struct NewSpace: Sendable {
    var space: String
    var spaceOwner: String
    var inviteURL: URL
}

/// An invite someone tapped, before they decide.
struct Invitation: Identifiable, Sendable {
    var id: String
    var from: String
    var fromID: String?
    /// iCloud's own record of the invite. Only `LiveCloud` looks inside.
    var metadata: (any Sendable)?
}

/// All a report sends. Whether Apple's check flagged the photo must never be added: that stays on the phone.
struct PhotoReport: Sendable {
    var photoFile: URL
    var words: String
    var reason: String
    var senderID: String?
}

/// Everything the app asks of iCloud. The live version is `LiveCloud`.
protocol Cloud: Sendable {
    func account() async -> CloudAccount
    /// Makes the shared space and a link that works once, for one person.
    func createSpace(me: Person) async throws -> NewSpace
    func newLink(for couple: Couple) async throws -> URL
    func join(_ invitation: Invitation, me: Person) async throws -> SpaceToClose
    func existingCouple() async throws -> Couple?
    func save(_ person: Person, in couple: Couple, tellPartner: Bool) async throws
    func send(_ photo: Photo, file: URL, in couple: Couple) async throws
    /// Deletes photos from both phones.
    func remove(_ ids: [String], in couple: Couple) async throws
    /// Clears old copies from iCloud. Both phones keep theirs.
    func clear(_ ids: [String], in couple: Couple) async throws
    /// Puts a heart on a received photo, or takes it back when the date is nil.
    func sendHeart(_ photo: String, at date: Date?, in couple: Couple) async throws
    func saveSince(_ day: String?, in couple: Couple) async throws
    func changes(in couple: Couple, since bookmark: Data?) async throws -> CloudChanges
    func close(_ space: SpaceToClose) async throws
    func subscribe(as side: Side) async throws
    func report(_ report: PhotoReport) async throws
    /// True if this account was shut out after a report. The terms explain this.
    func isBarred() async throws -> Bool
    func saveBlockList(_ people: [BlockedPerson]) async throws
    func blockList() async throws -> [BlockedPerson]
}
