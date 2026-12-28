import PhotosUI
import SwiftUI

/// Camera, then a few words, then (the first time) a name.
struct ComposeView: View {
    private enum Step { case camera, words, name }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var step = Step.camera
    @State private var picture: UIImage?
    @State private var data: Data?
    @State private var strokes: [Stroke] = []
    @State private var ink = Doodle.colors[0]
    @State private var isDrawing = false
    @State private var words = ""
    @State private var name = ""
    /// Saved, so closing the app keeps it with the unfinished photo.
    @AppStorage("draftFrame") private var frame = ""
    @State private var isSeeingPlus = false

    private var isFirst: Bool { model.state.couple == nil || model.state.couple?.stage == .ended }

    var body: some View {
        switch step {
        case .camera:
            CameraView(isFirst: isFirst) { model.store.deleteDraft(); dismiss() } picked: { picked in
                guard let small = Pictures.shrink(picked, to: Pictures.sentSize), let image = UIImage(data: small) else {
                    model.trouble = .failed(String(localized: "That photo couldn’t be read. Please try another one."))
                    return
                }
                data = small
                picture = image
                strokes = []
                frame = ""
                model.store.saveDraft(small, words: words)
                step = .words
            }
            .onAppear(perform: resume)
        case .words: wordsPage.onChange(of: words) { _, new in if let data { model.store.saveDraft(data, words: new) } }
        case .name: namePage.onAppear { if name.isEmpty { name = model.state.myName } }
        }
    }

    private var wordsPage: some View {
        VStack(spacing: 0) {
            HStack {
                Button { isDrawing = false; step = .camera } label: { Image(systemName: "chevron.backward").font(.system(size: 20, weight: .bold)).frame(width: 44, height: 44) }
                    .accessibilityLabel("Back")
                Spacer()
                Text(isDrawing ? "Draw on it" : "A few words?").accessibilityAddTraits(.isHeader)
                Spacer()
                // Later photos have one Send button, under the words.
                if isFirst { Button(action: next) { Text("Next").fingerSized() } } else { Color.clear.frame(width: 44, height: 44) }
            }
            .font(.sans(19, .headline))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .besideWindowButtons()
            Color.clear
                .overlay {
                    if let picture {
                        Image(uiImage: picture).resizable().scaledToFill().accessibilityLabel("Photo")
                    }
                }
                .overlay { if let picture { DoodleLayer(picture: picture.size, color: ink, isDrawing: isDrawing, strokes: $strokes, finished: keepDrawing) } }
                .overlay {
                    GeometryReader { photo in
                        // Smaller words on the small photo above the keyboard, so they all fit.
                        PhotoWords(words: words, detail: TimeWords(now: AppClock.now, here: .current).clock(in: TimeZone.current.identifier), size: min(21, photo.size.width * 0.11), frame: frame)
                            .frame(maxHeight: .infinity, alignment: .bottom)
                    }
                    .allowsHitTesting(false)
                }
                // Inside the white edge, which would cover half of it.
                .overlay { FrameView(frame).padding(5).allowsHitTesting(false) }
                .clipShape(PhotoShape())
                .overlay { PhotoShape().strokeBorder(.white, lineWidth: 6) }
                .aspectRatio(0.83, contentMode: .fit)
                .padding(14)
                // Takes the room the keyboard leaves free while drawing.
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // Beside the photo while the keyboard keeps it small, so they don't cover a face.
                .overlay(alignment: .topTrailing) {
                    if !isDrawing {
                        VStack(spacing: 10) {
                            Button { isDrawing = true } label: { Image(systemName: "scribble") }.buttonStyle(GlassButton()).accessibilityLabel("Draw on the photo")
                            if !isFirst { frameMenu }
                        }
                        .padding(28)
                    }
                }
            VStack(spacing: 12) {
                if isDrawing {
                    DoodleBar(color: $ink, strokes: $strokes, changed: keepDrawing) { isDrawing = false }
                } else {
                    WordField(label: "Up to \(Limits.words) letters", text: $words, limit: Limits.words, submit: next)
                    if !isFirst { Button("Send to \(model.state.partnerInline)", action: next).buttonStyle(BigButton()) }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
            .background(.white)
        }
        .background { HStack(spacing: 0) { LinearGradient.day; LinearGradient.night }.ignoresSafeArea() }
        .preferredColorScheme(.dark)
        .fullScreenCover(isPresented: $isSeeingPlus) { PlusView(isAboutFrames: true).ignoresSafeArea(.keyboard) }
    }

    /// Everyone sees the frames. Picking one without Plus opens the offer.
    private var frameMenu: some View {
        Menu {
            Button("No frame") { frame = "" }
            ForEach(Monthly.sets) { set in
                Button(set.title) { if model.hasPlus { frame = set.frame } else { seePlus() } }
            }
        } label: {
            Image(systemName: "photo.artframe")
        }
        .menuStyle(.button)
        .buttonStyle(GlassButton())
        .accessibilityLabel("Photo frame")
        .accessibilityValue(Monthly.set(named: frame)?.title ?? "None")
    }

    /// Closes the keyboard first. On iPad with iOS 27 the offer otherwise keeps a black band where the keyboard was.
    private func seePlus() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        isSeeingPlus = true
    }

    private var namePage: some View {
        SkyPage(left: SkyHalf(face: .man, isDay: true), right: SkyHalf(face: .woman, isDay: false, isMissing: true), fill: 0.8) {
            HStack {
                Button { step = .words } label: { Image(systemName: "chevron.backward") }.buttonStyle(GlassButton()).accessibilityLabel("Back")
                Spacer()
            }
        } content: {
            Title("Who’s it from?", size: 34)
            Say("They’ll see this name with your photos.").padding(.top, 8)
            WordField(label: "Your first name", text: $name, limit: Limits.name, contentType: .givenName, submit: create).padding(.top, 14)
            Button("Next", action: create)
                .buttonStyle(BigButton())
                .disabled(tidy(name, limit: Limits.name).isEmpty || model.isBusy)
                .agreementNote()
                .padding(.top, 12)
        }
    }

    /// Picks up a photo left unfinished when the app was closed.
    private func resume() {
        guard data == nil, let draft = model.store.draft, let image = UIImage(data: draft.picture) else { return }
        data = draft.picture
        picture = image
        words = draft.words
        step = .words
    }

    /// Puts the lines on the picture and saves it, so closing the app loses neither.
    private func keepDrawing() {
        guard let picture, let drawn = Doodle.draw(strokes, on: picture).jpegData(compressionQuality: 0.9) else { return }
        data = drawn
        model.store.saveDraft(drawn, words: words)
    }

    private func next() {
        guard let data else { return }
        if isFirst {
            step = .name
        } else if model.send(data, words: words, frame: Monthly.set(named: frame)?.frame) {
            dismiss()
        }
    }

    private func create() {
        guard let data, !tidy(name, limit: Limits.name).isEmpty, !model.isBusy else { return }
        Task { if await model.createSpace(name: name, picture: data, words: words) { model.sheet = nil } }
    }
}

private struct CameraView: View {
    var isFirst: Bool
    var close: () -> Void
    var picked: (Data) -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var camera = Camera()
    @State private var choice: PhotosPickerItem?
    @State private var angle: CGFloat = 90
    @State private var isTaking = false
    @State private var idea = 0

    var body: some View {
        Group {
            if camera.status == .asking {
                TroublePage(icon: "camera", title: "Show them\nwhat you see", text: "To take photos here, \(AppInfo.name) needs the camera. iOS asks you next.") {
                    Button("Continue") { Task { await camera.start() } }.buttonStyle(BigButton())
                }
            } else if camera.status == .refused {
                TroublePage(icon: "camera", title: "The camera\nis off", text: "You can turn it on in Settings, or pick a photo you already have.") {
                    PhotosPicker(selection: $choice, matching: .images) { Text("Pick a photo") }.buttonStyle(BigButton())
                    Button("Send words without a photo", action: writeOnly).buttonStyle(SmallLink())
                    Button("Open Settings") { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }.buttonStyle(SmallLink())
                    Button("Close", action: close).buttonStyle(SmallLink())
                }
            } else {
                viewfinder
            }
        }
        .task { await camera.start() }
        .onDisappear { camera.stop() }
        .onChange(of: choice) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) { picked(data) } else {
                    model.trouble = .failed(String(localized: "That photo couldn’t be opened. Please try another one."))
                }
                choice = nil
            }
        }
    }

    private func writeOnly() {
        let isDay = TimeWords(now: AppClock.now, here: .current).isDay(in: TimeZone.current.identifier)
        if let card = WordsCard.picture(isDay: isDay) { picked(card) }
    }

    private var canTake: Bool {
        #if DEBUG
        if DemoCloud.isOn { return true }
        #endif
        return camera.status == .ready
    }

    private func takePhoto() async -> Data? {
        #if DEBUG
        if DemoCloud.isOn { return DemoCloud.picture(DemoCloud.scene == "pair" ? "cakes" : "himp") }
        #endif
        return await camera.take(angle: angle)
    }

    @ViewBuilder private var missing: some View {
        #if DEBUG
        if DemoCloud.isOn, let data = DemoCloud.picture(DemoCloud.scene == "pair" ? "cakes" : "himp"), let image = UIImage(data: data) {
            Color.clear.overlay { Image(uiImage: image).resizable().scaledToFill().accessibilityHidden(true) }.clipped().ignoresSafeArea()
        }
        #endif
        if canTake == false {
            Text("No camera here. Pick a photo instead.").font(.sans(17)).foregroundStyle(.white)
        }
    }

    /// The newest ideas first.
    private var ideaButton: some View {
        let ideas = Monthly.sets.flatMap(\.ideas)
        return Button { idea += 1 } label: {
            Label(ideas[idea % ideas.count], systemImage: "lightbulb")
                .font(.sans(16, .callout)).foregroundStyle(.white).multilineTextAlignment(.leading)
                .padding(.horizontal, 18).padding(.vertical, 12)
                .background(Color.ink.opacity(0.6), in: RoundedRectangle(cornerRadius: 24))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Photo idea: \(ideas[idea % ideas.count])")
        .accessibilityHint("Shows another idea")
        .padding(.bottom, 14)
    }

    private var viewfinder: some View {
        ZStack {
            Color.ink.ignoresSafeArea()
            if camera.status == .ready {
                CameraPreview(camera: camera) { angle = $0 }.ignoresSafeArea().accessibilityHidden(true)
            } else if camera.status == .missing {
                missing
            }
            VStack {
                HStack {
                    Button(action: close) { Image(systemName: "xmark") }.accessibilityLabel("Close")
                    Spacer()
                    Text(isFirst ? "First photo" : "To \(model.state.partnerInline)")
                        .font(.sans(17)).foregroundStyle(.white).lineLimit(1)
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(Color.ink.opacity(0.42), in: Capsule())
                    Spacer()
                    Button { camera.flash.toggle() } label: { Image(systemName: camera.flash ? "bolt.fill" : "bolt.slash.fill") }
                        .accessibilityLabel(camera.flash ? "Flash on" : "Flash off")
                }
                .buttonStyle(GlassButton())
                .besideWindowButtons()
                Spacer()
                if model.hasPlus, !isFirst { ideaButton }
                HStack {
                    HStack(spacing: 12) {
                        PhotosPicker(selection: $choice, matching: .images) { Image(systemName: "photo.on.rectangle") }
                            .accessibilityLabel("Pick a photo")
                        Button(action: writeOnly) { Image(systemName: "textformat") }
                            .accessibilityLabel("Send words without a photo")
                    }
                    .buttonStyle(GlassButton())
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        isTaking = true
                        Task {
                            if let data = await takePhoto() { picked(data) }
                            isTaking = false
                        }
                    } label: {
                        Circle().fill(.white).frame(width: 64, height: 64).padding(7).overlay { Circle().strokeBorder(.white, lineWidth: 5) }
                    }
                    .disabled(!canTake || isTaking)
                    .opacity(canTake ? 1 : 0.4)
                    .accessibilityLabel("Take photo")
                    Button { camera.flip() } label: { Image(systemName: "arrow.triangle.2.circlepath") }
                        .buttonStyle(GlassButton()).accessibilityLabel("Switch camera")
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(.bottom, 20)
            }
            .padding(.horizontal, 22)
            .padding(.top, 6)
            .frame(maxWidth: 700)
        }
        .preferredColorScheme(.dark)
    }
}

/// Rounder on a large photo than on the small one above the keyboard, where round corners would cut the words.
private struct PhotoShape: InsettableShape {
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        RoundedRectangle(cornerRadius: min(40, rect.width * 0.2)).inset(by: inset).path(in: rect)
    }

    func inset(by amount: CGFloat) -> PhotoShape { PhotoShape(inset: inset + amount) }
}
