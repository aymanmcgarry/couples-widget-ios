/// What Plus adds in one month: a photo frame and ten photo ideas. Each arrives with a real app update.
struct MonthlySet: Identifiable, Sendable {
    /// The name sent with a photo. Never change it once released. A phone with an older version shows the photo without the frame.
    var frame: String
    var title: String
    var theme: String
    var ideas: [String]

    var id: String { frame }
}

/// Only what this version of the app contains. The next ones wait outside the app: see Later/README.md.
enum Monthly {
    /// Newest first.
    static let sets: [MonthlySet] = [.firstLight]

    static func set(named frame: String) -> MonthlySet? { sets.first { $0.frame == frame } }
}
