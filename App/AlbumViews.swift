import Photos
import SwiftUI

struct AlbumView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var opened: Photo?
    @State private var openedPair: HourPair?
    @State private var isSeeingPlus = false
    @State private var isManaging = false

    var body: some View {
        let state = model.state
        let words = TimeWords(now: .now, here: .current)
        let pairs = state.hourPairs(at: .now)
        let open = state.openPhotos(at: .now), older = state.olderPhotoCount(at: .now)
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Button { dismiss() } label: { Image(systemName: "chevron.backward").font(.system(size: 21, weight: .bold)).foregroundStyle(Color.ink).frame(width: 44, height: 44) }
                    .accessibilityLabel("Back")
                Title(state.couple?.partner == nil ? "Your photos" : "You and \(state.partnerInline)", size: 30).lineLimit(2)
                Spacer()
                if !state.photos.isEmpty {
                    Button { isManaging = true } label: { Image(systemName: "ellipsis").font(.system(size: 21, weight: .bold)).foregroundStyle(Color.ink).frame(width: 44, height: 44) }
                        .accessibilityLabel("Copy or delete all photos")
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
            .besideWindowButtons()
            ScrollView {
                if !pairs.isEmpty { HourPairRow(pairs: pairs) { openedPair = $0 } }
                if open.isEmpty { Say("Photos you send and receive show up here.").padding(24) }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                    ForEach(open) { photo in
                        Button { opened = photo } label: { tile(photo, words) }.buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                if older > 0 { olderCard(older).padding(16) }
            }
        }
        .background(.white)
        .preferredColorScheme(.light)
        .fullScreenCover(item: $opened) { PhotoView(photo: $0) }
        .fullScreenCover(item: $openedPair) { HourPairView(pair: $0) }
        .fullScreenCover(isPresented: $isSeeingPlus) { PlusView() }
        .sheet(isPresented: $isManaging) { YourPhotosView() }
    }

    private func tile(_ photo: Photo, _ words: TimeWords) -> some View {
        Group {
            if photo.check == .covered || photo.check == .waiting { CoveredPhoto(id: photo.id, compact: true) } else {
                PhotoImage(id: photo.id, small: true)
                    .overlay(alignment: .bottom) { PhotoWords(words: photo.fromMe ? String(localized: "You") : photo.name, detail: words.stamp(photo.sentAt, zone: photo.zone), size: 16, frame: photo.frame) }
                    .overlay { FrameView(photo.frame) }
                    .overlay(alignment: .topTrailing) { if photo.heartedAt != nil { HeartBadge().padding(12) } }
            }
        }
        .aspectRatio(1.04, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 30))
        .contentShape(RoundedRectangle(cornerRadius: 30))
    }

    private func olderCard(_ count: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(count == 1 ? "1 older photo" : "\(count) older photos").font(.sans(21, .title3))
            Text(count == 1 ? "Safe on this \(UIDevice.current.model). Plus opens it." : "Safe on this \(UIDevice.current.model). Plus opens them.").font(.sans(16, .callout, bold: false))
            Button("See Plus") { isSeeingPlus = true }.buttonStyle(BigButton(fill: .sun, text: .ink)).padding(.top, 10)
        }
        .foregroundStyle(.white)
        .padding(20)
        .background(Color.ink, in: RoundedRectangle(cornerRadius: 32))
    }
}

/// One photo, big, with its words and buttons under it.
struct PhotoPage<Buttons: View>: View {
    var photo: Photo
    var close: (() -> Void)?
    @ViewBuilder var buttons: Buttons
    @Environment(AppModel.self) private var model
    @State private var isReporting = false

    var body: some View {
        let photo = model.current(photo)
        let isCovered = photo.check == .covered || photo.check == .waiting
        let words = TimeWords(now: .now, here: .current)
        GeometryReader { space in
            VStack(spacing: 0) {
                Group {
                    if isCovered {
                        CoveredPhoto(id: photo.id).overlay(alignment: .center) {
                            VStack(spacing: 8) {
                                Text("This may be sensitive").font(.sans(30, .title))
                                Text("Nobody else knows it was covered.").font(.sans(17, .body, bold: false))
                            }
                            .foregroundStyle(.white).multilineTextAlignment(.center).padding(24).padding(.top, 150)
                        }
                    } else {
                        // A photo shaped much like the screen fills it. Any other is shown whole, over a soft copy of itself.
                        PhotoImage(id: photo.id, small: true)
                            .blur(radius: 40, opaque: true)
                            .overlay { WholePhoto(id: photo.id, top: space.safeAreaInsets.top) }
                            .overlay(alignment: .top) { LinearGradient(colors: [.ink.opacity(0.45), .clear], startPoint: .top, endPoint: .bottom).frame(height: space.safeAreaInsets.top * 1.6) }
                            .overlay(alignment: .bottom) {
                                PhotoWords(words: photo.words, detail: from(photo, words.stampThere(photo.sentAt, zone: photo.zone)), size: 32,
                                           sides: space.safeAreaInsets)
                            }
                            .clipped()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .reachingSides(space)
                .overlay(alignment: .topLeading) {
                    if let close {
                        Button(action: close) { Image(systemName: "xmark") }.buttonStyle(GlassButton()).accessibilityLabel("Close")
                            .padding(.leading, 20).padding(.top, space.safeAreaInsets.top + 6)
                            .containerCornerOffset(.leading)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if !isCovered { HeartOnPhoto(photo: photo).padding(.trailing, 20).padding(.top, space.safeAreaInsets.top + 6) }
                }
                VStack(spacing: 4) {
                    if isCovered {
                        HStack(spacing: 10) {
                            Button("Keep it covered") { if let close { close() } else { model.firstPhoto = nil } }.buttonStyle(BigButton())
                            Button("Show it") { model.uncover(photo) }.buttonStyle(BigButton(fill: .mist, text: .ink))
                        }
                    } else {
                        buttons
                    }
                    if !photo.fromMe { Button("Report this photo") { isReporting = true }.buttonStyle(SmallLink()) }
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 8)
                .frame(maxWidth: 560)
            }
            .ignoresSafeArea(edges: .top)
        }
        .background(.white)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $isReporting) { ReportView(photo: photo) }
        .onAppear { if photo.heartedAt != nil { model.heartsWereSeen() } }
    }
}

private func from(_ photo: Photo, _ time: String) -> String {
    photo.fromMe ? String(localized: "From you, \(time)") : String(localized: "From \(photo.name), \(time)")
}

private struct WholePhoto: View {
    var id: String
    var top: CGFloat
    @Environment(AppModel.self) private var model
    @State private var image: UIImage?

    var body: some View {
        GeometryReader { space in
            if let image {
                let stretch = (space.size.height / space.size.width) / (image.size.height / image.size.width)
                let fills = (0.8...1.25).contains(stretch)
                Image(uiImage: image).resizable().aspectRatio(contentMode: fills ? .fill : .fit)
                    .padding(.top, fills ? 0 : top)
                    .frame(width: space.size.width, height: space.size.height)
                    .clipped()
                    .accessibilityLabel("Photo")
            }
        }
        .task(id: id) { image = UIImage(contentsOfFile: model.store.photoFile(id).path(percentEncoded: false)) }
    }
}

struct PhotoView: View {
    var photo: Photo
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var isDeleting = false
    @State private var saved = false
    @State private var cannotSave = false
    @State private var isExplaining = false

    var body: some View {
        PhotoPage(photo: photo, close: { dismiss() }) {
            HStack(spacing: 10) {
                Button(saved ? "Saved" : "Save to Photos", action: startSaving).buttonStyle(BigButton()).disabled(saved)
                Button("Delete") { isDeleting = true }.buttonStyle(BigButton(fill: .mist, text: .ink))
            }
        }
        .alert("Delete this photo?", isPresented: $isDeleting) {
            Button("Delete", role: .destructive) {
                model.delete(photo)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: { Text(deleteNote) }
        .alert("Save to Photos", isPresented: $isExplaining) {
            Button("Continue") { Task { await save() } }
        } message: { Text("iOS asks you next. \(AppInfo.name) can only add photos. It can’t see the ones you have.") }
        .alert("It couldn’t be saved", isPresented: $cannotSave) {
            Button("Open Settings") { if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) } }
            Button("OK", role: .cancel) {}
        } message: { Text("\(AppInfo.name) needs permission to add photos to your library.") }
    }

    private var deleteNote: String {
        photo.space == model.state.couple?.space && model.state.couple?.stage != .ended
            ? String(localized: "It comes off both phones, unless one of you already saved it to Photos.")
            : String(localized: "It comes off this \(UIDevice.current.model), unless you already saved it to Photos.")
    }

    /// The first time, a word of explanation comes before the question from iOS.
    private func startSaving() {
        if PHPhotoLibrary.authorizationStatus(for: .addOnly) == .notDetermined { isExplaining = true } else { Task { await save() } }
    }

    private func save() async {
        let file = model.store.photoFile(photo.id)
        guard await PHPhotoLibrary.requestAuthorization(for: .addOnly) == .authorized else { cannotSave = true; return }
        do {
            try await addToLibrary(file)
            saved = true
        } catch { cannotSave = true }
    }
}

/// Photos runs its change on its own queue, so this stays off the main actor.
private nonisolated func addToLibrary(_ file: URL) async throws {
    try await PHPhotoLibrary.shared().performChanges { _ = PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: file) }
}
