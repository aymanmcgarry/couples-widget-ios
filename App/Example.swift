import SwiftUI

/// A pretend partner anyone can try before inviting a real one. It runs the same screens on a separate album
/// that disappears with it. Until someone shares for real, their widgets show the example too. Nothing is sent anywhere, and real photos and the real couple are never touched.
final class ExampleCloud: Cloud, PhotoChecker, @unchecked Sendable {
    static let partner = "Maya"
    static let there = "Europe/Copenhagen"

    let store: Store
    let isOn = false
    private let lock = NSLock()
    private var toAnswer: [String] = []

    init(now: Date = AppClock.now) {
        Store.deleteExample()
        store = Store(folder: Store.exampleFolder)
        let here = TimeZone.current.identifier, start = Self.morning(before: now, here: here)
        _ = try? store.update { state in
            state.couple = Couple(space: "example", spaceOwner: "example", side: .host, stage: .together,
                                  me: Person(name: local("You"), zone: here), partner: Person(name: Self.partner, zone: Self.there), partnerID: "example",
                                  since: Together.text(now.addingTimeInterval(-412 * 86400), in: .current))
            state.hasSeenWidgetGuide = true
            state.hasSeenOffer = true
            for (picture, fromMe, words, sentAt) in [
                ("harbor", false, local("on my way to work"), start.theirs),
                ("cakes", true, local("breakfast here"), start.mine),
                ("pup", true, local("look who I met"), min(start.theirs, start.mine).addingTimeInterval(-15 * 3600)),
            ] {
                guard let data = Self.picture(picture), let small = Pictures.shrink(data, to: Pictures.smallSize) else { continue }
                let id = "example-" + picture
                try? data.write(to: store.photoFile(id))
                try? small.write(to: store.smallFile(id))
                state.photos.append(Photo(id: id, space: "example", fromMe: fromMe, name: fromMe ? local("You") : Self.partner, words: words,
                                          sentAt: sentAt, zone: fromMe ? here : Self.there))
            }
        }
    }

    static func picture(_ name: String) -> Data? {
        Bundle.main.url(forResource: "example-" + name, withExtension: "jpg").flatMap { try? Data(contentsOf: $0) }
    }

    /// The last time it was 8:20 here, and the 8:05 there that is closest to it.
    static func morning(before now: Date, here: String) -> (theirs: Date, mine: Date) {
        func calendar(_ zone: String) -> Calendar {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: zone) ?? .current
            return calendar
        }
        func eight(_ minute: Int, _ zone: String, before date: Date) -> Date {
            calendar(zone).nextDate(after: date, matching: DateComponents(hour: 8, minute: minute), matchingPolicy: .nextTime, direction: .backward) ?? date
        }
        let mine = eight(20, here, before: now.addingTimeInterval(-60))
        var theirs = eight(5, there, before: mine.addingTimeInterval(12 * 3600))
        if theirs > now { theirs = eight(5, there, before: now) }
        return (theirs, mine)
    }

    // MARK: Answering

    func send(_ photo: Photo, file: URL, in couple: Couple) async throws { lock.withLock { toAnswer.append(photo.id) } }

    /// Every photo sent gets a heart and an answer, so the other half of the app can be seen too.
    func changes(in couple: Couple, since bookmark: Data?) async throws -> CloudChanges {
        let sent = lock.withLock { let sent = toAnswer; toAnswer = []; return sent }
        guard !sent.isEmpty, let data = Self.picture("sea") else { return CloudChanges() }
        let file = FileManager.default.temporaryDirectory.appending(path: "example-reply.jpg")
        try data.write(to: file)
        return CloudChanges(photos: [ArrivedPhoto(id: UUID().uuidString, side: .guest, words: local("wish you were here"), sentAt: AppClock.now, zone: Self.there, file: file)],
                            hearts: sent.map { ArrivedHeart(photo: $0, side: .guest, at: AppClock.now) })
    }

    func isSensitive(_ file: URL) async throws -> Bool { false }
    func account() async -> CloudAccount { .ready }
    func createSpace(me: Person) async throws -> NewSpace { throw CloudProblem.offline }
    func newLink(for couple: Couple) async throws -> URL { throw CloudProblem.offline }
    func join(_ invitation: Invitation, me: Person) async throws -> SpaceToClose { throw CloudProblem.offline }
    func existingCouple() async throws -> Couple? { nil }
    func save(_ person: Person, in couple: Couple, tellPartner: Bool) async throws {}
    func sendHeart(_ photo: String, at date: Date?, in couple: Couple) async throws {}
    func saveSince(_ day: String?, in couple: Couple) async throws {}
    func remove(_ ids: [String], in couple: Couple) async throws {}
    func clear(_ ids: [String], in couple: Couple) async throws {}
    func close(_ space: SpaceToClose) async throws {}
    func subscribe(as side: Side) async throws {}
    func report(_ report: PhotoReport) async throws {}
    func isBarred() async throws -> Bool { false }
    func saveBlockList(_ people: [BlockedPerson]) async throws {}
    func blockList() async throws -> [BlockedPerson] { [] }
}

/// Under the main screen's buttons while the example is on.
struct ExampleBar: View {
    @Environment(AppModel.self) private var model
    @State private var isSeeingTheirSide = false

    var body: some View {
        VStack(spacing: 0) {
            Text("This is an example. Nothing you do here is sent.").font(.sans(14, .footnote, bold: false)).foregroundStyle(Color.inkSoft).multilineTextAlignment(.center)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { buttons }
                VStack(spacing: 0) { buttons }
            }
        }
        .padding(.horizontal, 18)
        .fullScreenCover(isPresented: $isSeeingTheirSide) { TheirSideView() }
    }

    @ViewBuilder private var buttons: some View {
        Button("See \(model.state.partnerInline)’s side") { isSeeingTheirSide = true }.buttonStyle(SmallLink())
        Button("Leave the example") { AppModel.shared.endExample() }.buttonStyle(SmallLink())
    }
}

/// What the example partner sees: your newest photo in a widget on their Home Screen.
struct TheirSideView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let words = TimeWords(now: AppClock.now, here: TimeZone(identifier: ExampleCloud.there) ?? .current)
        SideOfSky {
            GeometryReader { space in
                VStack(spacing: 22) {
                    Text(words.clock(in: ExampleCloud.there)).font(.sans(54, .largeTitle)).foregroundStyle(.white)
                    if let photo = model.state.latestFromMe {
                        PhotoImage(id: photo.id)
                            .overlay(alignment: .bottom) { PhotoWords(words: photo.words, detail: words.stampThere(photo.sentAt, zone: photo.zone), size: 19) }
                            .frame(width: 210, height: 210)
                            .clipShape(RoundedRectangle(cornerRadius: 42))
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(54), spacing: 22), count: 4), spacing: 22) {
                        ForEach(0..<4) { _ in RoundedRectangle(cornerRadius: 14).fill(.white.opacity(0.35)).frame(width: 54, height: 54) }
                    }
                    .accessibilityHidden(true)
                }
                // Drawn for an iPhone, so it grows on an iPad.
                .scaleEffect(min(2, max(1, min(space.size.width / 430, space.size.height / 520))))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } content: {
            Title("On \(model.state.partnerInline)’s Home Screen", size: 30)
            Say("Your newest photo sits there with your local time, and changes when you send another.").padding(.top, 8)
            Button("Back") { dismiss() }.buttonStyle(BigButton()).padding(.top, 16)
        }
    }
}

/// A sky with something on it, and words below that scroll when they are large.
private struct SideOfSky<Art: View, Content: View>: View {
    @ViewBuilder var art: Art
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient.night.overlay { art }.clipped().ignoresSafeArea(edges: [.top, .horizontal])
            ScrollView {
                VStack(alignment: .leading, spacing: 0) { content }.padding(24).frame(maxWidth: 560, alignment: .leading).frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .fixedSize(horizontal: false, vertical: true)
            .background(.white)
        }
        .background(.white)
        .preferredColorScheme(.dark)
    }
}
