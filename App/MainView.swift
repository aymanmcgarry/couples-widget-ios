import StoreKit
import SwiftUI

struct MainView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.requestReview) private var requestReview

    var body: some View {
        let state = model.state
        let words = TimeWords(now: .now, here: .current)
        let halves = state.halves(at: words)
        let latest = state.latestFromPartner
        let pair = state.hourPairs(at: .now).first { $0.theirs.id == latest?.id }
        GeometryReader { space in
            let sky = space.size.height * 0.42
            ZStack(alignment: .top) {
                Color.white.ignoresSafeArea()
                FaceToFace(left: halves.left, right: halves.right, fill: 0.68)
                    .reachingSides(space)
                    .frame(height: sky + space.safeAreaInsets.top)
                    .overlay(alignment: .top) { tags(words).padding(.top, space.safeAreaInsets.top + 4) }
                    .offset(y: -space.safeAreaInsets.top)
                VStack(spacing: 0) {
                    card(latest, words)
                        .overlay(alignment: .topTrailing) { if let latest { HeartOnPhoto(photo: latest).padding(18) } }
                        .padding(.top, sky - 34)
                        .padding(.horizontal, 16)
                    if note == nil, let hearted = state.newHeart {
                        Button("\(state.partnerName) sent a heart for your photo") { model.sheet = .photo(hearted) }.buttonStyle(SmallLink()).padding(.top, 4).padding(.horizontal, 18)
                    } else if note == nil, let pair {
                        Button("\(words.hour(pair.hour)) for both of you. See them together") { model.sheet = .pair(pair) }.buttonStyle(SmallLink()).padding(.top, 4).padding(.horizontal, 18)
                    }
                    if let note { Text(note).font(.sans(15, .callout, bold: false)).foregroundStyle(Color.inkSoft).multilineTextAlignment(.center).padding(.top, 10).padding(.horizontal, 24) }
                    HStack(spacing: 10) {
                        Button { model.sheet = .album } label: { Image(systemName: "square.grid.2x2") }.buttonStyle(RoundButton()).accessibilityLabel("All photos")
                        Button { model.sheet = .compose } label: {
                            Text("Show \(state.partnerInline) your day").lineLimit(2).minimumScaleFactor(0.6).dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        }
                        .buttonStyle(BigButton())
                        Button { model.sheet = .settings } label: { Image(systemName: "gearshape") }.buttonStyle(RoundButton()).accessibilityLabel("Settings")
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                    if model.isExample { ExampleBar() }
                }
                .frame(maxWidth: 640)
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: model.sheet) { old, new in
            // Apple's own rating question, right after someone sends their 10th photo, and again at the 100th.
            let sent = model.state.photos.count(where: \.fromMe)
            guard old == .compose, new == nil, model.hasJustSent else { return }
            model.hasJustSent = false
            if [10, 100].contains(sent), !model.isExample, model.askedForRatingAt != sent {
                model.askedForRatingAt = sent
                requestReview()
            } else {
                Task { await model.showOfferOnce() }
            }
        }
    }

    private var note: String? {
        let waiting = model.state.waitingToSend.count
        guard model.isOffline else { return nil }
        if waiting == 0 { return model.state.heartsToSend.contains { $0.heartedAt != nil } ? String(localized: "Your heart is waiting for a signal. It sends itself.") : nil }
        return waiting == 1 ? String(localized: "Your photo is waiting for a signal. It sends itself.") : String(localized: "\(waiting) photos are waiting for a signal. They send themselves.")
    }

    private func tags(_ words: TimeWords) -> some View {
        let you = ClockTag(name: String(localized: "You"), zone: words.here.identifier, isRight: model.state.partnerIsLeft)
        let them = ClockTag(name: model.state.partnerName, zone: model.state.couple?.partner?.zone, isRight: !model.state.partnerIsLeft)
        return HStack(alignment: .top) {
            // The same width on both sides keeps the days in the middle, whatever the names are.
            Group { if model.state.partnerIsLeft { them } else { you } }.frame(maxWidth: .infinity, alignment: .leading)
            DaysTogether()
            Group { if model.state.partnerIsLeft { you } else { them } }.frame(maxWidth: .infinity, alignment: .trailing)
        }
        .keepsSides()
        .padding(.horizontal, 24)
        .frame(maxWidth: 1100)
        .besideWindowButtons()
    }

    @ViewBuilder private func card(_ photo: Photo?, _ words: TimeWords) -> some View {
        let shape = RoundedRectangle(cornerRadius: 40)
        if let photo {
            Button { model.sheet = .photo(photo) } label: {
                Group {
                    if photo.check == .covered || photo.check == .waiting {
                        CoveredPhoto(id: photo.id)
                    } else {
                        PhotoImage(id: photo.id)
                            .overlay(alignment: .bottom) { PhotoWords(words: photo.words, detail: String(localized: "Sent \(words.stampThere(photo.sentAt, zone: photo.zone))"), frame: photo.frame) }
                            .overlay { FrameView(photo.frame) }
                    }
                }
                .clipShape(shape)
                .overlay { shape.strokeBorder(.white, lineWidth: 6) }
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the photo")
        } else {
            VStack(spacing: 10) {
                Title("Nothing here yet", size: 26)
                Text("\(model.state.partnerName)’s first photo will land right here.")
                    .font(.sans(17, .body, bold: false)).foregroundStyle(Color.inkSoft).multilineTextAlignment(.center)
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.mist, in: shape)
            .overlay { shape.strokeBorder(.white, lineWidth: 6) }
        }
    }
}
