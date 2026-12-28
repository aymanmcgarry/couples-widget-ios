import Foundation

/// The two ways to pay for Plus, and the words that go with each. The names are Apple's product names.
enum PlusPlan: String, CaseIterable, Sendable {
    case yearly = "sill.plus.yearly"
    case monthly = "sill.plus.monthly"

    func button(_ price: String) -> String {
        self == .yearly ? local("Subscribe for \(price) a year") : local("Subscribe for \(price) a month")
    }

    func renewal(_ price: String) -> String {
        self == .yearly
            ? local("\(price) every year until you cancel in your Apple subscriptions. One payment covers both people.")
            : local("\(price) every month until you cancel in your Apple subscriptions. One payment covers both people.")
    }

    /// Under the price on its card.
    var period: String { self == .yearly ? local("a year, for both") : local("a month, for both") }
}
