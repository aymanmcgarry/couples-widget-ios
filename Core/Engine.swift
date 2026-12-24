import Foundation

/// Apple's on-device check for nudity and similar. It works only for people who turned on
/// Sensitive Content Warning, or children whose parents did. The answer never leaves the phone.
protocol PhotoChecker: Sendable {
    var isOn: Bool { get }
    func isSensitive(_ file: URL) async throws -> Bool
}

struct SyncReport: Sendable {
    var newPhotos = 0
    var partnerJoined = false
    var ended = false
    var refused = false
    var problem: CloudProblem?

    /// Adds a run that followed right after. Its problem counts, because it tried everything again.
    mutating func add(_ next: SyncReport) {
        newPhotos += next.newPhotos
        partnerJoined = partnerJoined || next.partnerJoined
        ended = ended || next.ended
        refused = refused || next.refused
        problem = next.problem
    }
}

/// Keeps this phone and iCloud in step. Used by the app, by background wake-ups and by the widget.
actor Engine {
    enum Caller { case app, widget }

    let store: Store
    let cloud: any Cloud
    let checker: any PhotoChecker
    private let caller: Caller
    /// Makes the small copy of a photo that widgets use.
    private let shrink: @Sendable (URL) -> Data?
    private var running: Task<SyncReport, Never>?
    /// Something was asked for while a run was on. That run may already be past it.
    private var isAskedAgain = false

    init(store: Store, cloud: any Cloud, checker: any PhotoChecker, caller: Caller = .app, shrink: @escaping @Sendable (URL) -> Data?) {
        self.store = store
        self.cloud = cloud
        self.checker = checker
        self.caller = caller
        self.shrink = shrink
    }

    /// Sends what is waiting, then fetches what is new. Calls that overlap share the work: one more run follows for all of them.
    func sync() async -> SyncReport {
        if let running {
            isAskedAgain = true
            return await running.value
        }
        let task = Task {
            var report = await run()
            while isAskedAgain {
                isAskedAgain = false
                report.add(await run())
            }
            running = nil
            return report
        }
        running = task
        return await task.value
    }

    private func run() async -> SyncReport {
        var report = SyncReport()
        do {
            if caller == .app { try await closeOldSpaces() }
            if store.read().couple.map({ $0.stage != .ended }) == true {
                if caller == .app { try await push() }
                try await fetch(into: &report)
                if caller == .app { try await tidyUp() }
            }
            if caller == .app { try await checkWaitingPhotos() }
            try store.update { $0.lastSync = .now }
        } catch let problem as CloudProblem {
            report.problem = problem
            if problem == .spaceGone {
                _ = try? store.update { $0.merge(CloudChanges(spaceIsGone: true)) }
                report.ended = true
            }
        } catch {
            report.problem = .other(error.localizedDescription)
        }
        // A photo that arrived before a problem still needs its check.
        if report.problem != nil, caller == .app { try? await checkWaitingPhotos() }
        return report
    }

    private func closeOldSpaces() async throws {
        let state = store.read()
        for space in state.toClose {
            try await cloud.close(space)
            try store.update { $0.toClose.removeAll { $0 == space } }
        }
    }

    private func push() async throws {
        let state = store.read()
        guard let couple = state.couple else { return }
        if state.personNeedsSaving {
            try await cloud.save(couple.me, in: couple, tellPartner: false)
            try store.update { if $0.couple?.me == couple.me { $0.personNeedsSaving = false } }
        }
        if !state.toRemove.isEmpty {
            try await cloud.remove(state.toRemove, in: couple)
            try store.update { $0.toRemove.removeAll { state.toRemove.contains($0) } }
        }
        for photo in state.waitingToSend {
            try await cloud.send(photo, file: store.photoFile(photo.id), in: couple)
            try store.update { state in
                if let index = state.photos.firstIndex(where: { $0.id == photo.id }) {
                    state.photos[index].delivered = true
                } else {
                    // Deleted while it was being sent, so take it back.
                    state.toRemove.append(photo.id)
                }
            }
        }
        for photo in state.heartsToSend {
            try await cloud.sendHeart(photo.id, at: photo.heartedAt, in: couple)
            try store.update { state in
                // Tapped again in the meantime: the newer one still has to go.
                if let index = state.photos.firstIndex(where: { $0.id == photo.id }), state.photos[index].heartedAt == photo.heartedAt {
                    state.photos[index].heartIsWaiting = nil
                }
            }
        }
        if couple.sinceIsWaiting == true {
            try await cloud.saveSince(couple.since, in: couple)
            try store.update { if $0.couple?.space == couple.space, $0.couple?.since == couple.since { $0.couple?.sinceIsWaiting = nil } }
        }
    }

    private func fetch(into report: inout SyncReport) async throws {
        guard let couple = store.read().couple else { return }
        let changes = try await cloud.changes(in: couple, since: store.read().bookmark)

        // Copy pictures first. If the phone is full, the bookmark doesn't move and the next run tries again.
        for photo in changes.photos {
            guard let file = photo.file, !FileManager.default.fileExists(atPath: store.photoFile(photo.id).path(percentEncoded: false)) else { continue }
            guard let small = shrink(file) else { continue }
            try small.write(to: store.smallFile(photo.id), options: .atomic)
            try FileManager.default.copyItem(at: file, to: store.photoFile(photo.id))
        }

        let result = try store.update { state -> MergeResult in
            // Sharing may have been stopped while this was downloading.
            guard state.couple?.space == couple.space else { return MergeResult() }
            return state.merge(changes)
        }
        let kept = Set(store.read().photos.map(\.id))
        store.deleteFiles(result.toDelete + changes.photos.map(\.id).filter { !kept.contains($0) })
        report.newPhotos = result.toSave.filter { $0.side != couple.side }.count
        report.partnerJoined = result.partnerJoined
        report.ended = result.ended
        report.refused = result.refused
        if result.refused || result.ended, caller == .app { try await closeOldSpaces() }
        // With the warning off there is nothing to check, so the widget can show new photos by itself.
        if !checker.isOn { try clearWaiting() }
    }

    private func tidyUp() async throws {
        let state = store.read()
        guard let couple = state.couple, couple.stage == .together else { return }
        let old = state.photosToClear()
        guard !old.isEmpty else { return }
        try await cloud.clear(old, in: couple)
        try store.update { state in
            for index in state.photos.indices where old.contains(state.photos[index].id) { state.photos[index].inCloud = false }
        }
    }

    private func clearWaiting() throws {
        try store.update { state in
            for index in state.photos.indices where state.photos[index].check == .waiting { state.photos[index].check = .clear }
        }
    }

    private func checkWaitingPhotos() async throws {
        let waiting = store.read().photos.filter { $0.check == .waiting }
        guard !waiting.isEmpty else { return }
        guard checker.isOn else { return try clearWaiting() }
        for photo in waiting {
            // If the check itself fails, cover the photo rather than guess.
            let sensitive = (try? await checker.isSensitive(store.photoFile(photo.id))) ?? true
            try store.update { state in
                if let index = state.photos.firstIndex(where: { $0.id == photo.id }) {
                    state.photos[index].check = sensitive ? .covered : .clear
                }
            }
        }
    }
}
