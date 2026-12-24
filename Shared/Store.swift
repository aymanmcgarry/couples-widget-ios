import Foundation

/// The one saved file and the photo folder that the app and its widgets share.
/// A lock file keeps the two from writing over each other.
struct Store: Sendable {
    let folder: URL

    static let shared: Store = {
        let manager = FileManager.default
        let base = manager.containerURL(forSecurityApplicationGroupIdentifier: AppInfo.group)
            ?? manager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return Store(folder: base.appending(path: "Sill", directoryHint: .isDirectory))
    }()

    init(folder: URL) {
        self.folder = folder
        try? FileManager.default.createDirectory(at: folder.appending(path: "photos"), withIntermediateDirectories: true)
    }

    private var stateFile: URL { folder.appending(path: "state.json") }

    func photoFile(_ id: String) -> URL { folder.appending(path: "photos/\(id).jpg") }
    /// A smaller copy, because widgets have very little memory.
    func smallFile(_ id: String) -> URL { folder.appending(path: "photos/\(id)-small.jpg") }

    func read() -> AppState {
        guard let data = try? Data(contentsOf: stateFile) else { return AppState() }
        return (try? JSONDecoder().decode(AppState.self, from: data)) ?? AppState()
    }

    /// Reads, changes and saves in one locked step.
    @discardableResult
    func update<T>(_ change: (inout AppState) -> T) throws -> T {
        let lock = open(folder.appending(path: "lock").path(percentEncoded: false), O_CREAT | O_RDWR, 0o600)
        if lock >= 0 { flock(lock, LOCK_EX) }
        defer { if lock >= 0 { flock(lock, LOCK_UN); close(lock) } }

        var state = AppState()
        if let data = try? Data(contentsOf: stateFile) {
            do {
                state = try JSONDecoder().decode(AppState.self, from: data)
            } catch {
                // Never overwrite a file we can't read. Keep it aside first.
                try? FileManager.default.copyItem(at: stateFile, to: folder.appending(path: "state-unreadable.json"))
            }
        }
        let result = change(&state)
        let data = try JSONEncoder().encode(state)
        try data.write(to: stateFile, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        return result
    }

    func deleteFiles(_ ids: [String]) {
        for id in ids {
            try? FileManager.default.removeItem(at: photoFile(id))
            try? FileManager.default.removeItem(at: smallFile(id))
        }
    }
}
