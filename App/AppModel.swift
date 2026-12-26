import SwiftUI
import UserNotifications
import WidgetKit

/// The state behind every screen.
@MainActor @Observable
final class AppModel {
    static let shared: AppModel = {
        // Left behind if the app was closed without leaving the example.
        Store.deleteExample()
        #if DEBUG
        if let demo = DemoCloud.fromLaunchArguments() { return AppModel(store: demo.store, cloud: demo, checker: demo) }
        #endif
        return AppModel(store: .shared, cloud: LiveCloud(), checker: AppleChecker())
    }()

    enum Sheet: Identifiable, Equatable {
        case compose, plus, settings, album, widgetGuide, together
        case photo(Photo), pair(HourPair)

        var id: String {
            switch self {
            case .compose: "compose"
            case .plus: "plus"
            case .settings: "settings"
            case .album: "album"
            case .widgetGuide: "widgetGuide"
            case .together: "together"
            case .photo(let photo): photo.id
            case .pair(let pair): "pair-" + pair.id
            }
        }
    }

    enum Trouble: Identifiable, Equatable {
        case noAccount, linkUsed, ownLink, alreadySharing, blockedPerson(BlockedPerson), refused
        case failed(String)

        var id: String { String(describing: self) }
    }

    /// Set while the example partner is open. It has its own album and never touches this one.
    private(set) var example: AppModel?
    var isExample: Bool { cloud is ExampleCloud }

    func startExample() {
        let cloud = ExampleCloud()
        example = AppModel(store: cloud.store, cloud: cloud, checker: cloud)
        WidgetCenter.shared.reloadAllTimelines()
    }

    func endExample() {
        guard example != nil else { return }
        example = nil
        Store.deleteExample()
        WidgetCenter.shared.reloadAllTimelines()
        // Plus bought in there counts out here as well.
        Task { await plus.check() }
    }

    private(set) var state: AppState
    let store: Store
    let cloud: any Cloud
    let plus: PlusStore
    private let engine: Engine

    var sheet: Sheet?
    var trouble: Trouble?
    var invitation: Invitation?
    /// Shown right after the partner's first photo arrives on a new phone.
    var firstPhoto: Photo?
    var isLookingForInvite = false
    var isOffline = false
    var isBusy = false
    var alertsAreOn = false
    var alertsWereAsked = false
    /// True from sending a photo until the main screen is back.
    @ObservationIgnored var hasJustSent = false
    /// The invite sheet has been offered. Until then the invite screen stays up.
    var inviteWasShown: Bool {
        didSet { UserDefaults.standard.set(inviteWasShown, forKey: "inviteWasShown") }
    }
    /// How many photos had been sent when we last asked for a rating, so closing the camera without sending never asks again.
    @ObservationIgnored var askedForRatingAt = UserDefaults.standard.integer(forKey: "askedForRatingAt") {
        didSet { UserDefaults.standard.set(askedForRatingAt, forKey: "askedForRatingAt") }
    }

    init(store: Store, cloud: any Cloud, checker: any PhotoChecker) {
        self.store = store
        self.cloud = cloud
        engine = Engine(store: store, cloud: cloud, checker: checker) { Pictures.shrink($0, to: Pictures.smallSize) }
        plus = PlusStore()
        state = store.read()
        inviteWasShown = UserDefaults.standard.bool(forKey: "inviteWasShown")
        plus.onChange = { [weak self] until in self?.plusChanged(until) }
        plus.start()
        // Someone who left in the middle of a photo comes back to it.
        if store.draft != nil, state.couple == nil || state.couple?.stage != .ended { sheet = .compose }
    }

    var hasPlus: Bool { state.hasPlus(at: .now) }

    private func change(_ edit: (inout AppState) -> Void) {
        do {
            try store.update(edit)
        } catch {
            trouble = .failed(String(localized: "This couldn’t be saved. Your iPhone may be out of space."))
        }
        reload()
    }

    private func reload() {
        var fresh = store.read()
        fresh.lastSync = state.lastSync
        guard fresh != state else { return }
        state = fresh
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: Keeping up to date

    /// Returns true if something new came in.
    @discardableResult
    func refresh() async -> Bool {
        // On its own, because iOS can be slow to answer this and photos must never wait for it.
        Task { await readAlertSetting() }
        if state.couple == nil, state.photos.isEmpty { await findExistingCouple() }

        let zone = TimeZone.current.identifier
        if let couple = state.couple, couple.me.zone != zone {
            change { $0.couple?.me.zone = zone; $0.personNeedsSaving = true }
        }
        let hadPhotos = state.latestFromPartner != nil
        let report = await engine.sync()
        reload()
        isOffline = report.problem == .offline
        if report.problem == .signedOut, state.couple != nil { trouble = .noAccount }
        if report.refused { trouble = .refused }
        if report.problem == .storageFull { trouble = .failed(storageFullNote) }
        if report.newPhotos > 0, !hadPhotos, !state.hasSeenWidgetGuide { firstPhoto = state.latestFromPartner }
        await checkBarred()
        return report.newPhotos > 0 || report.partnerJoined
    }

    /// A second device, or this phone after a reinstall, picks up where the other left off.
    private func findExistingCouple() async {
        guard await cloud.account() == .ready, let couple = try? await cloud.existingCouple() else { return }
        let blocked = (try? await cloud.blockList()) ?? []
        guard state.couple == nil else { return }
        inviteWasShown = true
        change { state in
            state.couple = couple
            state.myName = couple.me.name
            // They were already sharing before this phone, so the offer doesn't open by itself again.
            state.hasSeenOffer = true
            if couple.side == .guest { state.faces = Faces(me: .woman, partner: .man) }
            if state.blocked.isEmpty { state.blocked = blocked }
        }
        try? await cloud.subscribe(as: couple.side)
    }

    private func checkBarred() async {
        let key = "barCheckedOn", today = Calendar.current.startOfDay(for: .now)
        guard !isExample, state.couple != nil, UserDefaults.standard.object(forKey: key) as? Date != today || state.isBarred else { return }
        guard let barred = try? await cloud.isBarred() else { return }
        UserDefaults.standard.set(today, forKey: key)
        if barred != state.isBarred { change { $0.isBarred = barred } }
    }

    // MARK: Starting

    /// iCloud is checked before the camera, so nobody takes a photo that can't be sent.
    func startFirstPhoto() async {
        guard await accountIsReady() else { return }
        sheet = .compose
    }

    private func accountIsReady() async -> Bool {
        isBusy = true
        defer { isBusy = false }
        switch await cloud.account() {
        case .ready: return true
        case .signedOut: trouble = .noAccount
        case .unavailable: trouble = .failed(String(localized: "iCloud isn’t answering right now. Please try again in a moment."))
        }
        return false
    }

    /// Makes the shared space and queues the first photo. Returns false if it didn't work, so the photo isn't lost.
    func createSpace(name: String, picture: Data, words: String) async -> Bool {
        isBusy = true
        defer { isBusy = false }
        let me = person(named: name)
        do {
            let space = try await cloud.createSpace(me: me)
            inviteWasShown = false
            change { state in
                state.stopSharing()
                state.couple = Couple(space: space.space, spaceOwner: space.spaceOwner, side: .host, stage: .inviting, me: me, inviteURL: space.inviteURL)
                state.myName = me.name
            }
            guard send(picture, words: words) else { return false }
            try? await cloud.subscribe(as: .host)
            return true
        } catch {
            explain(error)
            return false
        }
    }

    private func person(named name: String) -> Person {
        Person(name: tidy(name, limit: Limits.name), zone: TimeZone.current.identifier, plusUntil: state.myPlusUntil)
    }

    func newInviteLink() async {
        guard let couple = state.couple, couple.stage == .inviting else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let url = try await cloud.newLink(for: couple)
            change { $0.couple?.inviteURL = url }
        } catch { explain(error) }
    }

    var inviteMessage: String {
        guard let link = state.couple?.inviteURL else { return "" }
        return String(localized: """
        I put a photo on your phone. Get \(AppInfo.name) first, then tap the second link.

        1. Get \(AppInfo.name): \(AppInfo.storePage)
        2. Open my photo: \(link.absoluteString)
        """)
    }

    // MARK: Joining

    func receive(_ new: Invitation, isMine: Bool) {
        endExample()
        sheet = nil
        if isMine {
            trouble = .ownLink
        } else if let id = new.fromID, let person = state.blocked.first(where: { $0.id == id }) {
            trouble = .blockedPerson(person)
        } else if new.id == state.couple?.space {
            return
        } else if state.couple?.stage == .together {
            trouble = .alreadySharing
        } else {
            invitation = new
        }
    }

    func join(_ invitation: Invitation, name: String) async {
        guard await accountIsReady() else { return }
        isBusy = true
        defer { isBusy = false }
        let me = person(named: name)
        do {
            let space = try await cloud.join(invitation, me: me)
            change { state in
                // Someone who had already taken a first photo for their own invite sends it here instead.
                let early = state.couple?.stage == .inviting ? state.photos.filter { $0.fromMe && $0.space == state.couple?.space } : []
                state.stopSharing()
                state.couple = Couple(space: space.space, spaceOwner: space.spaceOwner, side: .guest, stage: .together, me: me,
                                      partner: Person(name: invitation.from, zone: me.zone), partnerID: invitation.fromID)
                state.faces = Faces(me: .woman, partner: .man)
                state.myName = me.name
                for photo in early {
                    var moved = photo
                    moved.space = space.space
                    moved.delivered = false
                    state.photos.removeAll { $0.id == photo.id }
                    state.photos.append(moved)
                }
            }
            self.invitation = nil
            isLookingForInvite = false
            await refresh()
            try? await cloud.subscribe(as: .guest)
        } catch {
            if error as? CloudProblem == .linkUsed { self.invitation = nil }
            if error as? CloudProblem == .storageFull {
                trouble = .failed(String(localized: "\(invitation.from.isEmpty ? String(localized: "Your person") : invitation.from)’s iCloud storage is full, so you can’t join yet. The link still works once there is room."))
            } else { explain(error) }
        }
    }

    // MARK: Photos

    /// Saves the photo on this phone and sends it. Without a signal it waits and goes by itself later.
    @discardableResult
    func send(_ picture: Data, words: String, frame: String? = nil) -> Bool {
        guard let couple = state.couple, couple.stage != .ended else { return false }
        let id = UUID().uuidString
        guard let large = Pictures.shrink(picture, to: Pictures.sentSize), let small = Pictures.shrink(picture, to: Pictures.smallSize) else {
            trouble = .failed(String(localized: "That photo couldn’t be read. Please try another one."))
            return false
        }
        do {
            try large.write(to: store.photoFile(id), options: .atomic)
            try small.write(to: store.smallFile(id), options: .atomic)
        } catch {
            trouble = .failed(String(localized: "This couldn’t be saved. Your iPhone may be out of space."))
            return false
        }
        store.deleteDraft()
        hasJustSent = true
        change {
            $0.photos.append(Photo(id: id, space: couple.space, fromMe: true, name: couple.me.name, words: tidy(words, limit: Limits.words),
                                   sentAt: .now, zone: TimeZone.current.identifier, delivered: false, frame: hasPlus ? frame : nil))
        }
        refreshEvenIfClosed()
        return true
    }

    /// Asks iOS for a little extra time, so closing the app right away doesn't stop what was just sent.
    private func refreshEvenIfClosed() {
        Task {
            let task = UIApplication.shared.beginBackgroundTask()
            await refresh()
            UIApplication.shared.endBackgroundTask(task)
        }
    }

    func toggleHeart(_ photo: Photo) {
        change { $0.toggleHeart(photo.id, at: .now) }
        refreshEvenIfClosed()
    }

    func heartsWereSeen() {
        if state.photos.contains(where: { $0.heartIsNew == true }) { change { $0.heartsWereSeen() } }
    }

    func setSince(_ day: String?) {
        change { $0.setSince(day) }
        refreshEvenIfClosed()
    }

    func delete(_ photo: Photo) {
        change { $0.removePhoto(photo.id) }
        store.deleteFiles([photo.id])
        Task { await refresh() }
    }

    func deleteAllPhotos() {
        let ids = state.photos.map(\.id)
        change { $0.removeAllPhotos() }
        store.deleteFiles(ids)
        Task { await refresh() }
    }

    func uncover(_ photo: Photo) {
        change { state in
            if let index = state.photos.firstIndex(where: { $0.id == photo.id }) { state.photos[index].check = .uncovered }
        }
    }

    /// The newest saved version of a photo, since a check may finish while it is on screen.
    func current(_ photo: Photo) -> Photo { state.photos.first { $0.id == photo.id } ?? photo }

    // MARK: Safety

    func report(_ photo: Photo, reason: String, alsoBlock: Bool) async -> Bool {
        isBusy = true
        defer { isBusy = false }
        do {
            try await cloud.report(PhotoReport(photoFile: store.photoFile(photo.id), words: photo.words, reason: reason, senderID: state.couple?.partnerID))
            if alsoBlock, photo.space == state.couple?.space { block() }
            return true
        } catch {
            explain(error)
            return false
        }
    }

    func stopSharing() {
        if isExample { return Self.shared.endExample() }
        change { $0.stopSharing() }
        sheet = nil
        Task { await refresh() }
    }

    func block() {
        if isExample { return Self.shared.endExample() }
        change { $0.blockPartner(at: .now) }
        sheet = nil
        let list = state.blocked
        Task {
            await refresh()
            try? await cloud.saveBlockList(list)
        }
    }

    func unblock(_ person: BlockedPerson) {
        change { $0.blocked.removeAll { $0.id == person.id } }
        let list = state.blocked
        Task { try? await cloud.saveBlockList(list) }
    }

    // MARK: Settings

    func rename(_ name: String) {
        let name = tidy(name, limit: Limits.name)
        guard !name.isEmpty, name != state.couple?.me.name else { return }
        change { $0.couple?.me.name = name; $0.myName = name; $0.personNeedsSaving = true }
        Task { await refresh() }
    }

    func setReplay(_ on: Bool) { change { $0.replay = on } }
    func setFaces(_ faces: Faces) { change { $0.faces = faces } }
    func finishWidgetGuide() { change { $0.hasSeenWidgetGuide = true } }

    func offerWasSeen() {
        if !state.hasSeenOffer { change { $0.hasSeenOffer = true } }
    }

    /// Opens the offer by itself, once ever, after someone sends a photo and it reaches their person.
    /// Doing anything else in the meantime calls it off until the next photo they send.
    func showOfferOnce() async {
        for step in 1...20 {
            try? await Task.sleep(for: .milliseconds(500))
            guard !state.hasSeenOffer, sheet == nil, trouble == nil, invitation == nil, firstPhoto == nil,
                  UIApplication.shared.applicationState == .active else { return }
            // Two seconds to see their own screen again, then as soon as the photo has arrived.
            guard step >= 4, state.isOfferDue(at: .now), !plus.products.isEmpty, !plus.couldNotLoad else { continue }
            sheet = .plus
            return
        }
    }

    private func plusChanged(_ until: Date?) {
        guard until != state.myPlusUntil else { return }
        change { state in
            state.myPlusUntil = until
            if state.couple != nil {
                state.couple?.me.plusUntil = until
                state.personNeedsSaving = true
            }
        }
        Task { await refresh() }
    }

    // MARK: Alerts

    private func readAlertSetting() async {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        alertsAreOn = status == .authorized || status == .provisional
        alertsWereAsked = status != .notDetermined
    }

    func askForAlerts() async {
        if alertsWereAsked, !alertsAreOn {
            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { await UIApplication.shared.open(url) }
            return
        }
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        await readAlertSetting()
    }

    // MARK: Links and problems

    func open(_ url: URL) {
        guard url.scheme == "sill" else { return }
        sheet = nil
        if url.host() == "camera", state.couple?.stage == .together { sheet = .compose }
    }

    /// The shared photos count toward the iCloud storage of whoever sent the invite.
    private var storageFullNote: String {
        state.couple?.side == .guest
            ? String(localized: "\(state.partnerName)’s iCloud storage is full, so photos can’t be sent. They wait on this phone and send themselves once there is room.")
            : String(localized: "Your iCloud storage is full, so photos can’t be sent. You can make room in the Settings app.")
    }

    private func explain(_ error: any Error) {
        switch error as? CloudProblem {
        case .offline: trouble = .failed(String(localized: "There’s no connection to iCloud right now. Nothing is lost. Please try again in a moment."))
        case .signedOut: trouble = .noAccount
        case .linkUsed: trouble = .linkUsed
        case .storageFull: trouble = .failed(String(localized: "Your iCloud storage is full. You can make room in the Settings app."))
        default: trouble = .failed(String(localized: "iCloud couldn’t do that just now. Please try again."))
        }
    }
}
