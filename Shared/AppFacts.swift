import SwiftUI

extension AppState {
    var partnerName: String {
        let name = couple?.partner?.name ?? ""
        return name.isEmpty ? String(localized: "Your person") : name
    }

    /// In the middle of a sentence.
    var partnerInline: String {
        let name = couple?.partner?.name ?? ""
        return name.isEmpty ? String(localized: "your person") : name
    }

    /// The person who sent the invite is always on the left, so both phones show the same picture.
    var partnerIsLeft: Bool { couple?.side == .guest }

    func halves(at words: TimeWords) -> (left: SkyHalf, right: SkyHalf) {
        let mine = SkyHalf(face: faces.me, isDay: words.isDay(in: words.here.identifier))
        let theirs = SkyHalf(face: faces.partner, isDay: couple?.partner.map { words.isDay(in: $0.zone) } ?? false,
                             isMissing: couple?.partner == nil)
        return partnerIsLeft ? (theirs, mine) : (mine, theirs)
    }
}
