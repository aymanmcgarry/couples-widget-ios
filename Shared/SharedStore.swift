import Foundation

extension Store {
    /// The folder both the app and its widgets can reach.
    static let shared: Store = {
        let manager = FileManager.default
        let base = manager.containerURL(forSecurityApplicationGroupIdentifier: AppInfo.group)
            ?? manager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return Store(folder: base.appending(path: "Sill", directoryHint: .isDirectory))
    }()

    /// The example partner's album. It exists only while the example is open.
    static let exampleFolder = shared.folder.deletingLastPathComponent().appending(path: "SillExample", directoryHint: .isDirectory)

    /// What widgets show: the real photos. Someone who isn't sharing with anyone yet and has the example open sees the example,
    /// so every widget can be tried alone. If the app was closed without leaving the example, that ends after an hour.
    static func forWidgets(now: Date = .now) -> Store {
        guard shared.read().couple == nil,
              let started = (try? FileManager.default.attributesOfItem(atPath: exampleFolder.path(percentEncoded: false)))?[.creationDate] as? Date,
              now.timeIntervalSince(started) < 3600 else { return shared }
        return Store(folder: exampleFolder)
    }

    static func deleteExample() { try? FileManager.default.removeItem(at: exampleFolder) }
}
