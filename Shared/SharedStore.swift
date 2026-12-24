import Foundation

extension Store {
    /// The folder both the app and its widgets can reach.
    static let shared: Store = {
        let manager = FileManager.default
        let base = manager.containerURL(forSecurityApplicationGroupIdentifier: AppInfo.group)
            ?? manager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return Store(folder: base.appending(path: "Sill", directoryHint: .isDirectory))
    }()
}
