import Foundation

enum AppInfo {
    static let name = "Sill"
    static let group = "group.app.sill.couple"
    static let cloud = "iCloud.app.sill.couple"

    static let contactAddress = "inquiries@jobcatcherapp.com"
    static let privacyPage = "https://jobcatcherapp.com/privacy/sill"
    static let helpPage = "https://jobcatcherapp.com/support/sill"
    static let termsPage = URL(string: "https://jobcatcherapp.com/terms")!

    // Fill this in once Apple gives the app its page. scripts/preflight.sh stops a release build while it is missing.
    static let storePage = "[App Store link]"

    static let appleTerms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    /// Where Apple lists and cancels subscriptions.
    static let applePlans = URL(string: "https://apps.apple.com/account/subscriptions")!

    static func isFilledIn(_ value: String) -> Bool { !value.hasPrefix("[") }
}
