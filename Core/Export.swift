import Foundation

/// A copy of someone's photos to keep anywhere they like. Always free, also for photos that need Plus to open here.
enum Export {
    /// Puts every photo into the folder, named by day, time and person, with a list of the words and hearts, and the "together since" date. Returns how many were copied.
    /// Covered photos stay out until the person has chosen to see them.
    static func copy(_ photos: [Photo], since: String? = nil, from store: Store, to folder: URL) throws -> Int {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var used: Set<String> = []
        var list: [String] = []
        for photo in photos.sorted(by: { $0.sentAt < $1.sentAt }) where photo.check == .clear || photo.check == .uncovered {
            let source = store.photoFile(photo.id)
            guard FileManager.default.fileExists(atPath: source.path) else { continue }
            let plain = name(photo)
            var name = plain, number = 2
            while !used.insert(name.lowercased()).inserted { name = "\(plain) \(number)"; number += 1 }
            let target = folder.appending(path: name + ".jpg")
            // A link takes no extra room. Copying is for when that isn't possible.
            do { try FileManager.default.linkItem(at: source, to: target) } catch { try FileManager.default.copyItem(at: source, to: target) }
            list.append((photo.words.isEmpty ? name : "\(name): \(photo.words)") + (photo.heartedAt == nil ? "" : " ♥"))
        }
        let count = list.count
        if let since { list.insert(local("Together since") + ": " + since, at: 0) }
        try Data((list.joined(separator: "\n") + "\n").utf8).write(to: folder.appending(path: "photos.txt"))
        return count
    }

    /// "2026-12-24 17.29 Maya", on the sender's clock.
    static func name(_ photo: Photo) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: photo.zone) ?? .current
        formatter.dateFormat = "yyyy-MM-dd HH.mm"
        let person = photo.name.components(separatedBy: CharacterSet(charactersIn: "/\\:?*\"<>|").union(.controlCharacters)).joined(separator: " ")
        return "\(formatter.string(from: photo.sentAt)) \(person)".trimmingCharacters(in: .whitespaces)
    }
}
