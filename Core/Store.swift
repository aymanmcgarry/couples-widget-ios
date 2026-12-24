import Foundation

/// The one saved file and the photo folder that the app and its widgets share.
/// A lock file keeps the two from writing over each other.
struct Store: Sendable {
    let folder: URL

    init(folder: URL) {
        self.folder = folder
        try? FileManager.default.createDirectory(at: folder.appending(path: "photos"), withIntermediateDirectories: true)
    }

    private var stateFile: URL { folder.appending(path: "state.json") }

    func photoFile(_ id: String) -> URL { folder.appending(path: "photos/\(id).jpg") }
    /// A smaller copy, because widgets have very little memory.
    func smallFile(_ id: String) -> URL { folder.appending(path: "photos/\(id)-small.jpg") }

    /// The last version that was read back without trouble.
    private var backupFile: URL { folder.appending(path: "state-backup.json") }

    /// The file as the version before this one left it.
    private var olderFile: URL { folder.appending(path: "state-older.json") }

    func read() -> AppState {
        (decode(stateFile) ?? decode(backupFile))?.migrated() ?? AppState()
    }

    private func decode(_ file: URL) -> AppState? {
        (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(AppState.self, from: $0) }
    }

    /// Reads, changes and saves in one locked step.
    @discardableResult
    func update<T>(_ change: (inout AppState) -> T) throws -> T {
        let lock = open(folder.appending(path: "lock").path, O_CREAT | O_RDWR, 0o600)
        if lock >= 0 { flock(lock, LOCK_EX) }
        defer { if lock >= 0 { flock(lock, LOCK_UN); close(lock) } }

        let saved = decode(stateFile)
        if let saved {
            // Renaming is one step, so a crash can't leave both files half-written.
            if (try? JSONEncoder().encode(saved).write(to: backupFile, options: .atomic)) == nil { throw CocoaError(.fileWriteOutOfSpace) }
        }
        if let saved, saved.version != Format.saved {
            // Kept until the next change of format, in case an update turns out to have lost something.
            try? FileManager.default.removeItem(at: olderFile)
            try? FileManager.default.copyItem(at: stateFile, to: olderFile)
        }
        var state = saved?.migrated() ?? read()
        let result = change(&state)
        let data = try JSONEncoder().encode(state)
        #if os(iOS)
        // Widgets must be able to read this while the phone is locked.
        try data.write(to: stateFile, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try data.write(to: stateFile, options: .atomic)
        #endif
        return result
    }

    // MARK: A photo not sent yet

    private var draftFile: URL { folder.appending(path: "draft.jpg") }
    private var draftWordsFile: URL { folder.appending(path: "draft.txt") }

    /// Keeps the photo and words someone is working on, so closing the app loses nothing.
    func saveDraft(_ picture: Data, words: String) {
        try? picture.write(to: draftFile, options: .atomic)
        try? Data(words.utf8).write(to: draftWordsFile, options: .atomic)
    }

    var draft: (picture: Data, words: String)? {
        guard let picture = try? Data(contentsOf: draftFile) else { return nil }
        return (picture, (try? String(contentsOf: draftWordsFile, encoding: .utf8)) ?? "")
    }

    func deleteDraft() {
        try? FileManager.default.removeItem(at: draftFile)
        try? FileManager.default.removeItem(at: draftWordsFile)
    }

    func deleteFiles(_ ids: [String]) {
        for id in ids {
            try? FileManager.default.removeItem(at: photoFile(id))
            try? FileManager.default.removeItem(at: smallFile(id))
        }
    }
}
