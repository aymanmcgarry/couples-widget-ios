import SwiftUI

/// Both photos of a pair beside each other, each with that person's own clock. The partner keeps the side they have at the top of the app.
struct HourPairPicture: View {
    var pair: HourPair
    var size: CGFloat
    @Environment(AppModel.self) private var model

    var body: some View {
        let photos = model.state.partnerIsLeft ? [pair.theirs, pair.mine] : [pair.mine, pair.theirs]
        HStack(spacing: size * 0.18) {
            ForEach(photos) { photo in
                PhotoImage(id: photo.id, small: size < 20)
                    .overlay(alignment: .bottom) {
                        PhotoWords(words: photo.fromMe ? String(localized: "You") : photo.name,
                                   detail: TimeWords(now: photo.sentAt, here: .current).clock(in: photo.zone), size: size, frame: photo.frame)
                            .readsNormally()
                    }
                    .overlay { FrameView(photo.frame) }
                    .clipped()
            }
        }
        .keepsSides()
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: size < 20 ? 30 : 40))
        .accessibilityElement(children: .combine)
    }
}

/// The row at the top of all photos. Not there until two photos match.
struct HourPairRow: View {
    var pairs: [HourPair]
    var open: (HourPair) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Title("Same hour", size: 21).padding(.horizontal, 16)
            ScrollView(.horizontal) {
                LazyHStack(spacing: 10) {
                    ForEach(pairs) { pair in
                        Button { open(pair) } label: { HourPairPicture(pair: pair, size: 16).frame(width: 264, height: 152) }.buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
            .scrollIndicators(.hidden)
            .frame(height: 152)
        }
        .padding(.bottom, 18)
    }
}

/// One pair, big.
struct HourPairView: View {
    var pair: HourPair
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let hour = TimeWords(now: AppClock.now, here: .current).hour(pair.hour)
        let apart = Duration.seconds(max(pair.apart, 60)).formatted(.units(allowed: [.hours, .minutes], width: .wide, maximumUnitCount: 1))
        VStack(spacing: 0) {
            HStack {
                Button { dismiss() } label: { Image(systemName: "xmark") }.buttonStyle(GlassButton()).accessibilityLabel("Close")
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .besideWindowButtons()
            HourPairPicture(pair: pair, size: 24)
                .padding(6)
                .background(.white, in: RoundedRectangle(cornerRadius: 46))
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
            VStack(alignment: .leading, spacing: 6) {
                Title("\(hour) for both of you", size: 32)
                Say("Sent \(apart) apart, at the same hour of your days.")
            }
            .padding(24)
            .frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity)
            .background(.white)
        }
        .background { HStack(spacing: 0) { LinearGradient.day; LinearGradient.night }.ignoresSafeArea() }
        .background(alignment: .bottom) { Color.white.ignoresSafeArea().frame(height: 60) }
        .preferredColorScheme(.dark)
    }
}
