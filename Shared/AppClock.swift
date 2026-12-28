import Foundation

/// The time every screen shows. Only the tests stop it, so that two runs show the same.
enum AppClock {
    static var now: Date { at(.now) }

    static func at(_ date: Date) -> Date {
        #if DEBUG
        let stopped = UserDefaults.standard.double(forKey: "demoNow")
        if stopped > 0 { return Date(timeIntervalSince1970: stopped) }
        #endif
        return date
    }
}
