import SwiftUI

struct IntroView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let words = TimeWords(now: AppClock.now, here: .current)
        SkyPage(left: SkyHalf(face: .man, isDay: true), right: SkyHalf(face: .woman, isDay: false)) {
            HStack(alignment: .top) {
                ClockTag(name: String(localized: "You"), zone: words.here.identifier)
                Spacer()
                ClockTag(name: String(localized: "Them"), isRight: true)
            }
            .keepsSides()
        } content: {
            Title("Far apart,\nstill in sight", size: 38)
            Say("Send a photo. It shows up right on their Home Screen, and theirs shows up on yours.").padding(.top, 12)
            Button("Take the first photo") { Task { await model.startFirstPhoto() } }
                .buttonStyle(BigButton())
                .disabled(model.isBusy)
                .padding(.top, 22)
            Button("I got an invite") { model.isLookingForInvite = true }.buttonStyle(SmallLink())
            Button("Try it with an example partner") { model.startExample() }.buttonStyle(SmallLink())
            if !model.state.photos.isEmpty {
                Button("See our photos") { model.sheet = .album }.buttonStyle(SmallLink())
            }
        }
    }
}

/// For people who install the app and open it instead of going back to the link.
struct FindMessageView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Title("Your photo is\nin the message", size: 38).besideWindowButtons()
                    Say("Go back to the text you were sent and tap the second link. It brings you straight here.")
                    VStack(spacing: 12) {
                        HStack(spacing: 14) {
                            Image(systemName: "checkmark.circle.fill").font(.system(size: 34)).foregroundStyle(Color.inkSoft)
                            Text("1. Get \(AppInfo.name)").font(.sans(17))
                            Spacer()
                        }
                        .padding(16)
                        .background(.white, in: RoundedRectangle(cornerRadius: 24))
                        .opacity(0.65)
                        VStack(alignment: .leading, spacing: 0) {
                            FaceToFace(left: SkyHalf(face: .man, isDay: true), right: SkyHalf(face: .woman, isDay: false), fill: 0.84).frame(height: 140)
                            Text("2. Tap this one").font(.sans(17)).padding(16)
                        }
                        .background(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 24))
                        .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(Color.sky, lineWidth: 5) }
                    }
                    .foregroundStyle(Color.ink)
                    .padding(20)
                    .background(Color.mist, in: RoundedRectangle(cornerRadius: 34))
                    .padding(.top, 10)
                }
                .padding(.horizontal, 24)
                .padding(.top, 30)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            VStack(spacing: 0) {
                Button("Open Messages") { if let url = URL(string: "sms:") { openURL(url) } }.buttonStyle(BigButton())
                Button("Start my own instead") { model.isLookingForInvite = false }.buttonStyle(SmallLink())
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 10)
            .frame(maxWidth: 560)
        }
        .background(.white)
        .preferredColorScheme(.light)
    }
}

struct InviteView: View {
    @Environment(AppModel.self) private var model
    @State private var isSharing = false

    var body: some View {
        GeometryReader { space in
            VStack(spacing: 0) {
                HStack(spacing: 0) { LinearGradient.day; LinearGradient.night }
                    .reachingSides(space)
                    .overlay {
                        if let photo = model.state.latestFromMe {
                            PhotoImage(id: photo.id)
                                .overlay(alignment: .bottom) { PhotoWords(words: photo.words, detail: String(localized: "Ready to send"), size: 21) }
                                .clipShape(RoundedRectangle(cornerRadius: 40))
                                .overlay { RoundedRectangle(cornerRadius: 40).strokeBorder(.white, lineWidth: 6) }
                                .aspectRatio(0.83, contentMode: .fit)
                                .padding(.top, space.safeAreaInsets.top + 20)
                                .padding(.bottom, 26)
                        }
                    }
                VStack(alignment: .leading, spacing: 0) {
                    Title("Now invite\nyour person", size: 37)
                    Say("Your photo opens when they tap your link. The link works once, for one person.").padding(.top, 12)
                    Button { isSharing = true } label: { Label("Send the invite", systemImage: "square.and.arrow.up") }
                        .buttonStyle(BigButton())
                        .padding(.top, 22)
                    Button("Not yet") { model.inviteWasShown = true }.buttonStyle(SmallLink())
                }
                .padding(24)
                .frame(maxWidth: 560, alignment: .leading)
                .frame(maxWidth: .infinity)
                .background(.white)
                .layoutPriority(1)
            }
            .ignoresSafeArea(edges: .top)
        }
        .background(.white)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $isSharing) {
            ShareSheet(text: model.inviteMessage) { sent in
                isSharing = false
                if sent { model.inviteWasShown = true }
            }
        }
    }
}

struct WaitingView: View {
    @Environment(AppModel.self) private var model
    @State private var isSharing = false
    @State private var isAskingToReplace = false

    var body: some View {
        let words = TimeWords(now: AppClock.now, here: .current)
        let halves = model.state.halves(at: words)
        SkyPage(left: halves.left, right: halves.right) {
            HStack(alignment: .top) {
                ClockTag(name: String(localized: "You"), zone: words.here.identifier)
                Spacer()
                Button { model.sheet = .settings } label: { Image(systemName: "gearshape.fill") }
                    .buttonStyle(GlassButton())
                    .accessibilityLabel("Settings")
            }
            .keepsSides()
        } content: {
            Title("Saving them\na spot")
            HStack(spacing: 16) {
                if let photo = model.state.latestFromMe {
                    // An example of the widget, so the wait starts with something to look forward to.
                    PhotoImage(id: photo.id, small: true)
                        .overlay(alignment: .bottom) { PhotoWords(words: photo.words, detail: words.stamp(photo.sentAt, zone: photo.zone), size: 13) }
                        .frame(width: 124, height: 124)
                        .clipShape(RoundedRectangle(cornerRadius: 26))
                        .accessibilityHidden(true)
                }
                Say("They haven’t joined yet. Your photo will look like this on their Home Screen.")
            }
            .padding(.top, 14)
            Group {
                if model.alertsAreOn {
                    Button("Send the link again") { isSharing = true }.buttonStyle(BigButton())
                } else {
                    Button { Task { await model.askForAlerts() } } label: { Label("Tell me when they join", systemImage: "bell") }.buttonStyle(BigButton())
                    Button("Send the link again") { isSharing = true }.buttonStyle(SmallLink())
                }
            }
            .padding(.top, 14)
            Button("Make a new link") { isAskingToReplace = true }.buttonStyle(SmallLink())
        }
        .sheet(isPresented: $isSharing) { ShareSheet(text: model.inviteMessage) { _ in isSharing = false } }
        .alert("Make a new link?", isPresented: $isAskingToReplace) {
            Button("Make a new link") {
                Task {
                    await model.newInviteLink()
                    if model.trouble == nil { isSharing = true }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { Text("The old link will stop working.") }
        // The app's dark blue can't be read on the question's dark gray.
        .tint(nil as Color?)
    }
}

struct JoinView: View {
    var invitation: Invitation
    @Environment(AppModel.self) private var model
    @State private var name = ""

    var body: some View {
        let from = invitation.from.isEmpty ? String(localized: "Your person") : invitation.from
        SkyPage(left: SkyHalf(face: .man, isDay: true), right: SkyHalf(face: .woman, isDay: false), fill: 0.8) {
            HStack {
                Spacer()
                Button { model.invitation = nil } label: { Image(systemName: "xmark") }.buttonStyle(GlassButton()).accessibilityLabel("Not now")
            }
        } content: {
            Title("\(from) sent you a photo", size: 32)
            Say("Join to put photos on each other’s Home Screen. Only you two can see them.").padding(.top, 8)
            WordField(label: "Your first name", text: $name, limit: Limits.name, contentType: .givenName, submit: join).padding(.top, 14)
            Button(invitation.from.isEmpty ? "Join" : "Join \(from)", action: join)
                .buttonStyle(BigButton())
                .disabled(tidy(name, limit: Limits.name).isEmpty || model.isBusy)
                .agreementNote()
                .padding(.top, 12)
        }
        .onAppear { if name.isEmpty { name = model.state.myName } }
    }

    private func join() {
        guard !tidy(name, limit: Limits.name).isEmpty, !model.isBusy else { return }
        Task { await model.join(invitation, name: name) }
    }
}

/// The first photo a new pair receives, full size, before the app asks for anything.
struct FirstPhotoView: View {
    var photo: Photo
    @Environment(AppModel.self) private var model
    @State private var step = 0

    var body: some View {
        switch step {
        case 0:
            PhotoPage(photo: photo) {
                Button("Put it on my Home Screen") { step = model.alertsAreOn || model.alertsWereAsked ? 2 : 1 }.buttonStyle(BigButton())
                Button("Later") { finish() }.buttonStyle(SmallLink())
            }
        case 1:
            AlertsView { step = 2 }
        default:
            WidgetGuideView(done: finish)
        }
    }

    private func finish() {
        model.finishWidgetGuide()
        model.firstPhoto = nil
    }
}

struct AlertsView: View {
    var done: () -> Void
    @Environment(AppModel.self) private var model
    @State private var isAsking = false

    var body: some View {
        let halves = model.state.halves(at: TimeWords(now: AppClock.now, here: .current))
        SkyPage(left: halves.left, right: halves.right) { EmptyView() } content: {
            Title("Know the moment\none arrives")
            Say("One when a photo or a heart arrives, nothing else. It also helps your widget change faster.").padding(.top, 12)
            // Apple asks for a neutral button here: the choice belongs to its own question.
            Button("Continue", action: ask).buttonStyle(BigButton()).disabled(isAsking).padding(.top, 22)
        }
    }

    private func ask() {
        isAsking = true
        Task {
            await model.askForAlerts()
            moveOn()
        }
        Task {
            // Apple's question makes the app inactive. If it still hasn't come up, iOS isn't answering, and nobody should be stuck here.
            try? await Task.sleep(for: .seconds(4))
            if UIApplication.shared.applicationState == .active { moveOn() }
        }
    }

    private func moveOn() {
        guard isAsking else { return }
        isAsking = false
        done()
    }
}

/// Apple makes people add widgets by hand, so this shows the exact taps.
struct WidgetGuideView: View {
    var done: (() -> Void)?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Title("Put it on your\nHome Screen").besideWindowButtons()
                    step("1. Press and hold an empty spot", text: .ink) { LinearGradient.day } art: {
                        LazyVGrid(columns: Array(repeating: GridItem(.fixed(22), spacing: 8), count: 4), spacing: 8) {
                            ForEach(0..<8) { spot in
                                if spot == 7 { Circle().fill(.white).frame(width: 26, height: 26) } else {
                                    RoundedRectangle(cornerRadius: 6).fill(.white.opacity(0.55)).frame(width: 22, height: 22)
                                }
                            }
                        }
                        .frame(width: 124)
                    }
                    step("2. Tap Edit, then Add Widget", text: .white) { LinearGradient.night } art: {
                        Text("Add Widget").font(.sans(14, .footnote)).foregroundStyle(.black).padding(.horizontal, 12).padding(.vertical, 9)
                            .background(.white, in: RoundedRectangle(cornerRadius: 14))
                    }
                    step("3. Search \(AppInfo.name), tap it, tap Add Widget", text: .ink) { Color.sun } art: {
                        FaceToFace(left: SkyHalf(face: .man, isDay: true), right: SkyHalf(face: .woman, isDay: false), fill: 0.86)
                            .frame(width: 72, height: 72).clipShape(RoundedRectangle(cornerRadius: 17))
                    }
                }
                .padding(24)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            VStack(spacing: 4) {
                Button("Got it") { if let done { done() } else { dismiss() } }.buttonStyle(BigButton())
                Text("Then swipe up to go to your Home Screen").font(.sans(15, .callout, bold: false)).foregroundStyle(Color.inkSoft).padding(.vertical, 8)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: 560)
        }
        .background(.white)
        .preferredColorScheme(.light)
    }

    private func step(_ words: LocalizedStringResource, text: Color, @ViewBuilder fill: () -> some View, @ViewBuilder art: () -> some View) -> some View {
        HStack(spacing: 16) {
            Text(words).font(.sans(20, .title3)).foregroundStyle(text).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            art().accessibilityHidden(true)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
        .frame(minHeight: 128)
        .background(fill())
        .clipShape(RoundedRectangle(cornerRadius: 34))
    }
}

/// The other person stopped. It looks the same whether they stopped or blocked.
struct EndedView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let state = model.state
        let halves = state.halves(at: TimeWords(now: AppClock.now, here: .current))
        SkyPage(left: halves.left.missing(state.partnerIsLeft), right: halves.right.missing(!state.partnerIsLeft)) { EmptyView() } content: {
            Title("Sharing has\nstopped")
            Say("No new photos will arrive from \(state.partnerInline). The ones you have are still on this \(UIDevice.current.model).").padding(.top, 12)
            Button("Invite someone") { model.stopSharing() }.buttonStyle(BigButton()).padding(.top, 22)
            if !state.photos.isEmpty { Button("See our photos") { model.sheet = .album }.buttonStyle(SmallLink()) }
        }
    }
}
