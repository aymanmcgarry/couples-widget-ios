#if DEBUG
import Foundation
import UIKit

/// A pretend iCloud for the simulator, which has no Apple account. Left out of release builds
/// (see EXCLUDED_SOURCE_FILE_NAMES in project.yml). Start it with: -demo new | inviting | invited | together | plus | many | covered | ended | offline | signedOut | usedLink | cameraOff | cameraNew | answer | pair | slow
final class DemoCloud: Cloud, PhotoChecker, @unchecked Sendable {
    static let scene: String? = UserDefaults.standard.string(forKey: "demo")
    static var isOn: Bool { scene != nil }

    static func picture(_ name: String) -> Data? {
        // The photos of the example partner are in the app anyway.
        (Bundle.main.url(forResource: "demo-" + name, withExtension: "jpg") ?? Bundle.main.url(forResource: "example-" + name, withExtension: "jpg")).flatMap { try? Data(contentsOf: $0) }
    }

    let store: Store
    private let scene: String
    private(set) var isOn: Bool
    private var partnerHasLeft = false

    static func fromLaunchArguments() -> DemoCloud? { scene.map(DemoCloud.init) }

    private init(scene: String) {
        self.scene = scene
        isOn = scene == "covered"
        // -demoKeep YES uses one folder, to test closing and reopening the app.
        let keeps = UserDefaults.standard.bool(forKey: "demoKeep")
        let folder = FileManager.default.temporaryDirectory.appending(path: "demo-" + (keeps ? "kept-" + scene : UUID().uuidString))
        store = Store(folder: folder)
        UserDefaults.standard.set(scene != "inviting", forKey: "inviteWasShown")
        try? store.update { self.fill(&$0) }
        if ["invited", "usedLink"].contains(scene) {
            Task { @MainActor in
                AppModel.shared.receive(Invitation(id: "demo", from: "Leo", fromID: "leo-id"), isMine: false)
            }
        }
    }

    private func fill(_ state: inout AppState) {
        guard !["new", "invited", "usedLink", "cameraOff", "cameraNew", "signedOut"].contains(scene) else { return }
        // A kept folder carries on where it stopped.
        guard state.couple == nil else { return }
        let now = AppClock.now, here = TimeZone.current.identifier, there = "Europe/Madrid"
        let partner = UserDefaults.standard.string(forKey: "demoPartner") ?? "Maya"
        let isWaiting = ["inviting", "waiting"].contains(scene)
        state.couple = Couple(space: "demo", spaceOwner: "me", side: .host, stage: isWaiting ? .inviting : scene == "ended" ? .ended : .together,
                              me: Person(name: "Leo", zone: here), partner: isWaiting ? nil : Person(name: partner, zone: there), partnerID: "maya-id",
                              inviteURL: URL(string: "https://www.icloud.com/share/demo"))
        state.myName = "Leo"
        state.hasSeenWidgetGuide = true
        // "answer" is the moment before the first reply: her photo is here, and nothing has been sent back.
        state.hasSeenOffer = scene != "answer"
        if scene == "plus" { state.couple?.partner?.plusUntil = now.addingTimeInterval(30 * 86400) }
        // No faces in the pictures for the App Store.
        let samples: [(String, Bool, Double, String)] = scene == "pair" ? [
            ("harbor", false, 0, "on my way to work"), ("cakes", true, 0, "breakfast here"), ("pup", true, 60, "look who I met"), ("sea", false, 90, "wish you were here"),
        ] : isWaiting ? [("himp", true, 0.1, "hi from here")] : [
            ("her", false, 0.2, "miss you"), ("himp", true, 1, "hi from here"), ("harbor", false, 44, "lunch is this way"),
            ("pup", true, 60, "look who I met"), ("sea", false, 90, "wish you were here"), ("street", true, 100, ""),
        ]
        let many = UserDefaults.standard.integer(forKey: "demoCount")
        let count = many > 0 ? many : scene == "many" ? 54 : scene == "answer" ? 1 : samples.count
        for index in 0..<count {
            let (picture, mine, hours, words) = samples[index % samples.count]
            guard let data = UserDefaults.standard.bool(forKey: "demoStripes") ? Self.stripes : Self.picture(picture) else { continue }
            let id = "demo-\(index)", age = hours + Double(index / samples.count) * 120
            try? data.write(to: store.photoFile(id))
            try? Pictures.shrink(data, to: Pictures.smallSize)?.write(to: store.smallFile(id))
            state.photos.append(Photo(id: id, space: "demo", fromMe: mine, name: mine ? "Leo" : partner, words: UserDefaults.standard.string(forKey: "demoWords") ?? words, sentAt: now.addingTimeInterval(-age * 3600),
                                      zone: mine ? here : there, check: scene == "covered" && index == 0 ? .covered : .clear,
                                      frame: scene == "plus" ? [Monthly.sets[0].frame, nil, "fromANewerVersion"][index % 3] : nil))
        }
        if scene == "pair" {
            // 8:05 in Madrid, then 8:20 in Chicago on the same day.
            var madrid = Calendar(identifier: .gregorian)
            madrid.timeZone = TimeZone(identifier: there)!
            let hers = madrid.nextDate(after: now.addingTimeInterval(-8 * 3600), matching: DateComponents(hour: 8, minute: 5), matchingPolicy: .nextTime, direction: .backward)!
            var chicago = Calendar(identifier: .gregorian)
            chicago.timeZone = TimeZone(identifier: "America/Chicago")!
            let his = chicago.nextDate(after: hers, matching: DateComponents(hour: 8, minute: 20), matchingPolicy: .nextTime)!
            state.photos[0].sentAt = hers
            state.photos[1].sentAt = his
            state.photos[1].zone = "America/Chicago"
        }
        if ["pair", "many"].contains(scene) {
            let days = UserDefaults.standard.object(forKey: "demoDays") == nil ? 412 : UserDefaults.standard.integer(forKey: "demoDays")
            state.couple?.since = Together.text(now.addingTimeInterval(-Double(days) * 86400), in: .current)
            // Maya's heart on his newest photo.
            state.photos[1].heartedAt = now
            state.photos[1].heartIsNew = scene == "many"
        }
        if UserDefaults.standard.bool(forKey: "demoBlocked") { state.blocked = [BlockedPerson(id: "sam-id", name: "Sam", date: now)] }
        if scene == "offline" { state.photos[1].delivered = false }
    }

    /// Lines so fine that only the full-size photo shows them.
    private static var stripes: Data? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 1080, height: 1600), format: format).jpegData(withCompressionQuality: 0.95) { page in
            UIColor.white.setFill()
            page.fill(CGRect(x: 0, y: 0, width: 1080, height: 1600))
            UIColor.black.setFill()
            for x in stride(from: 0, to: 1080, by: 4) { page.fill(CGRect(x: x, y: 0, width: 2, height: 1600)) }
        }
    }

    private func check() throws { if scene == "offline" { throw CloudProblem.offline } }

    func isSensitive(_ file: URL) async throws -> Bool { true }
    func account() async -> CloudAccount { scene == "signedOut" ? .signedOut : .ready }
    func createSpace(me: Person) async throws -> NewSpace { NewSpace(space: "demo", spaceOwner: "me", inviteURL: URL(string: "https://www.icloud.com/share/demo")!) }
    func newLink(for couple: Couple) async throws -> URL { URL(string: "https://www.icloud.com/share/demo2")! }
    func join(_ invitation: Invitation, me: Person) async throws -> SpaceToClose {
        if scene == "usedLink" { throw CloudProblem.linkUsed }
        return SpaceToClose(space: "demo", spaceOwner: "leo", side: .guest)
    }
    func existingCouple() async throws -> Couple? { nil }
    func save(_ person: Person, in couple: Couple, tellPartner: Bool) async throws { try check() }
    func send(_ photo: Photo, file: URL, in couple: Couple) async throws {
        if scene == "slow" { try await Task.sleep(for: .seconds(20)) }
        try check()
    }
    func sendHeart(_ photo: String, at date: Date?, in couple: Couple) async throws { try check() }
    func saveSince(_ day: String?, in couple: Couple) async throws { try check() }
    func remove(_ ids: [String], in couple: Couple) async throws { try check() }
    func clear(_ ids: [String], in couple: Couple) async throws { try check() }
    func close(_ space: SpaceToClose) async throws { try check() }
    func subscribe(as side: Side) async throws {}
    func report(_ report: PhotoReport) async throws { try check() }
    func isBarred() async throws -> Bool { false }
    func saveBlockList(_ people: [BlockedPerson]) async throws {}
    func blockList() async throws -> [BlockedPerson] { [] }

    func changes(in couple: Couple, since bookmark: Data?) async throws -> CloudChanges {
        try check()
        guard couple.side == .guest, bookmark == nil else { return CloudChanges() }
        // The invited person receives Leo's first photo.
        let file = FileManager.default.temporaryDirectory.appending(path: "first.jpg")
        try Self.picture("himp")?.write(to: file)
        return CloudChanges(people: [.host: Person(name: "Leo", zone: "America/Chicago")],
                            photos: [ArrivedPhoto(id: "first", side: .host, words: "hi from here", sentAt: AppClock.now.addingTimeInterval(-600), zone: "America/Chicago", file: file)],
                            bookmark: Data([1]))
    }
}
#endif
