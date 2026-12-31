import SwiftUI

struct BigButton: ButtonStyle {
    var fill = Color.ink
    var text = Color.white
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.sans(18, .headline))
            .multilineTextAlignment(.center)
            .foregroundStyle(text)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(fill, in: RoundedRectangle(cornerRadius: 29))
            .opacity(isEnabled ? (configuration.isPressed ? 0.82 : 1) : 0.45)
            .contentShape(Rectangle())
    }
}

struct SmallLink: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.sans(16, .callout))
            .foregroundStyle(Color.ink)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 44)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(Rectangle())
    }
}

/// A round button beside the main one.
struct RoundButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 22, weight: .semibold))
            .foregroundStyle(Color.ink)
            .frame(width: 58, height: 58)
            .background(Color.mist, in: Circle())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// An icon button on top of a photo or the sky.
struct GlassButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 18, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 46, height: 46)
            .background(Color.ink.opacity(configuration.isPressed ? 0.7 : 0.42), in: Circle())
            .contentShape(Circle())
    }
}

struct Title: View {
    var text: LocalizedStringResource
    var size: CGFloat = 36
    init(_ text: LocalizedStringResource, size: CGFloat = 36) { self.text = text; self.size = size }

    var body: some View {
        Text(text)
            .font(.sans(size, .largeTitle))
            // Arabic letters join up, so they can't be moved closer.
            .tracking(Writing.isArabic ? 0 : -size * 0.03)
            .foregroundStyle(Color.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

struct Say: View {
    var text: LocalizedStringResource
    init(_ text: LocalizedStringResource) { self.text = text }

    var body: some View {
        Text(text)
            .font(.sans(17, .body, bold: false))
            .foregroundStyle(Color.inkSoft)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
    }
}

extension View {
    /// On iPad an app can sit in a small window, and then Apple's three window buttons cover its top corner.
    /// Moves a row of buttons or a title beside them. Changes nothing in full screen and on iPhone.
    func besideWindowButtons() -> some View { modifier(BesideWindowButtons()) }
}

extension View {
    /// Makes small words as easy to tap as Apple asks for. Goes on the label, inside the button.
    func fingerSized() -> some View { frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }
}

extension View {
    /// iPhone Duo keeps its clock in a strip beside the app. Skies and photos go under it, words and buttons stay out.
    /// Anything laid over the view after this keeps to the middle.
    func reachingSides(_ space: GeometryProxy) -> some View {
        padding(.leading, -space.safeAreaInsets.leading).padding(.trailing, -space.safeAreaInsets.trailing)
    }
}

private extension EdgeInsets {
    var withoutBottom: EdgeInsets { EdgeInsets(top: top, leading: leading, bottom: 0, trailing: trailing) }
}

/// Padding instead of Apple's own containerCornerOffset, which keeps the old height when a title needs a second line.
private struct BesideWindowButtons: ViewModifier {
    @State private var covered: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .padding(.leading, covered)
            .onGeometryChange(for: CGFloat.self) { space in
                // The round corner of a sheet counts as well, but it is small and covers nothing.
                let width = space.containerCornerInsets.topLeading.width
                return width > 40 ? width : 0
            } action: {
                // Only iPad has window buttons. On iPhone with iOS 27 this would be the round corner of the screen itself.
                covered = UIDevice.current.userInterfaceIdiom == .pad ? $0 : 0
            }
    }
}

/// A name and that person's clock, on the sky.
struct ClockTag: View {
    var name: String
    var zone: String?
    var isRight = false
    @Environment(AppModel.self) private var model

    var body: some View {
        TimelineView(.everyMinute) { moment in
            VStack(alignment: isRight ? .trailing : .leading, spacing: 1) {
                Text(name).font(.sans(20, .title3)).lineLimit(1).minimumScaleFactor(0.7).readsNormally()
                if let zone {
                    Text(TimeWords(now: AppClock.at(moment.date), here: .current).clock(in: zone)).font(.sans(17, .body, bold: false)).readsNormally()
                }
            }
            .foregroundStyle(.white)
            .shadow(color: .ink.opacity(0.35), radius: 5, y: 1)
        }
        // Bigger than this, two clocks side by side cover the faces.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .combine)
    }
}

/// The app's main layout: the split sky on top takes whatever room the words below leave.
/// With very large text the words scroll.
struct SkyPage<Tags: View, Content: View>: View {
    var left: SkyHalf
    var right: SkyHalf
    var fill: CGFloat = 0.72
    /// Words that just came up. The page scrolls to the view with the id "news", which can be below the edge on a small iPhone.
    var news: String?
    @ViewBuilder var tags: Tags
    @ViewBuilder var content: Content
    @State private var wordsHeight: CGFloat = 330
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        GeometryReader { space in
            VStack(spacing: 0) {
                // Smaller faces under very large text, so the clocks above them stay readable.
                FaceToFace(left: left, right: right, fill: textSize.isAccessibilitySize ? min(fill, 0.54) : fill)
                    .reachingSides(space)
                    .overlay(alignment: .top) {
                        tags
                            .padding(.horizontal, 24)
                            .padding(.top, space.safeAreaInsets.top + 6)
                            .frame(maxWidth: 1100)
                            .besideWindowButtons()
                    }
                ScrollViewReader { page in
                    ScrollView { words.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { wordsHeight = $0 } }
                        .scrollBounceBehavior(.basedOnSize)
                        .onChange(of: news) { if news != nil { withAnimation { page.scrollTo("news", anchor: .bottom) } } }
                }
                // With the keyboard open on a small iPhone, the terms under the button need the room more than the picture does.
                .frame(height: min(wordsHeight, space.size.height * (space.size.height < 480 ? 0.82 : 0.7)))
                .background(.white)
            }
            .ignoresSafeArea(edges: .top)
        }
        .background(.white)
        .preferredColorScheme(.dark)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 10)
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity)
    }
}

/// A page about something that went wrong or is needed first: the icon sits on the sun and moon.
struct TroublePage<Buttons: View>: View {
    var icon: String
    var title: LocalizedStringResource
    var text: LocalizedStringResource
    @ViewBuilder var buttons: Buttons

    var body: some View {
        GeometryReader { space in
            VStack(spacing: 0) {
                HStack(spacing: 0) { LinearGradient.day; LinearGradient.night }
                    .overlay {
                        HStack(spacing: 0) { Color.sun; Color.moon }
                            .frame(width: 210, height: 210)
                            .clipShape(Circle())
                            .overlay { Image(systemName: icon).font(.system(size: 80, weight: .medium)).foregroundStyle(Color.ink) }
                            .padding(space.safeAreaInsets.withoutBottom)
                    }
                    .clipped()
                    .reachingSides(space)
                    .accessibilityHidden(true)
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Title(title)
                        Say(text)
                    }
                    .padding(24)
                    .frame(maxWidth: 560, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
                VStack(spacing: 4) { buttons }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 10)
                    .frame(maxWidth: 560)
            }
            .ignoresSafeArea(edges: .top)
        }
        .background(.white)
        .preferredColorScheme(.dark)
    }
}

/// A photo file filling whatever space it is given.
struct PhotoImage: View {
    var id: String
    var small = false
    @Environment(AppModel.self) private var model
    @State private var image: UIImage?

    var body: some View {
        Color.mist
            .overlay {
                // Whatever shows this photo says what it is.
                if let image { Image(uiImage: image).resizable().scaledToFill().accessibilityHidden(true) }
            }
            .clipped()
            .task(id: id) {
                let store = model.store
                let file = small ? store.smallFile(id) : store.photoFile(id)
                image = await Task.detached { UIImage(contentsOfFile: file.path(percentEncoded: false))?.preparingForDisplay() }.value
            }
    }
}

/// What a covered photo looks like until the person decides.
struct CoveredPhoto: View {
    var id: String
    var compact = false

    var body: some View {
        PhotoImage(id: id, small: true)
            .blur(radius: 45, opaque: true)
            .saturation(0.6)
            .brightness(-0.25)
            .clipped()
            .overlay {
                Image(systemName: "eye.slash")
                    .font(.system(size: compact ? 24 : 34, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Covered photo. It may be sensitive.")
    }
}

/// Words and time along the bottom of a photo.
struct PhotoWords: View {
    var words: String
    var detail: String
    var size: CGFloat = 26
    /// The photo's frame, which would otherwise cover the first letter.
    var frame: String?
    /// Extra room at the sides, for a photo that goes under the clock of an iPhone Duo.
    var sides = EdgeInsets()

    var body: some View {
        if FrameView(frame) == nil { text(room: 0) } else {
            // The frame grows with the photo, so the room for it does too.
            GeometryReader { photo in
                text(room: FrameView.room(in: photo.size)).frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
    }

    private func text(room: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            if !words.isEmpty { Text(words).font(.sans(size, .title2)).fixedSize(horizontal: false, vertical: true) }
            Text(detail).font(.sans(max(size * 0.6, 13), .callout, bold: false))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, size * 0.85 + room)
        .padding(.leading, sides.leading)
        .padding(.trailing, sides.trailing)
        .padding(.bottom, size * 0.75 + room)
        .padding(.top, size * 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient.shade)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .accessibilityElement(children: .combine)
    }
}

/// The labelled box people type in.
struct WordField: View {
    var label: LocalizedStringResource
    @Binding var text: String
    var limit: Int
    var contentType: UITextContentType?
    var submit: () -> Void = {}
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.sans(14, .footnote, bold: false)).foregroundStyle(Color.inkSoft)
            TextField("", text: $text)
                .font(.sans(21, .title3))
                .foregroundStyle(Color.ink)
                .tint(.sky)
                .textContentType(contentType)
                .submitLabel(.done)
                .focused($isFocused)
                .onSubmit(submit)
                .onChange(of: text) { _, new in if new.count > limit { text = String(new.prefix(limit)) } }
                .accessibilityLabel(Text(label))
                // Keeps the keyboard light too, on pages with a dark status bar.
                .environment(\.colorScheme, .light)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(Color.mist, in: RoundedRectangle(cornerRadius: 20))
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
        .onAppear { isFocused = true }
    }
}

/// The share sheet, reporting back when it closes.
struct ShareSheet: UIViewControllerRepresentable {
    var text = ""
    var file: URL?
    var done: (Bool) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let sheet = UIActivityViewController(activityItems: [file ?? text], applicationActivities: nil)
        sheet.completionWithItemsHandler = { _, sent, _, _ in done(sent) }
        return sheet
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

extension View {
    /// Words over the agreement people accept by continuing.
    func agreementNote() -> some View {
        VStack(spacing: 0) {
            self
            NavigationLinkToTerms()
        }
    }
}

struct NavigationLinkToTerms: View {
    @State private var isOpen = false

    var body: some View {
        Button { isOpen = true } label: { Text("By continuing you agree to the terms").fingerSized() }
            .font(.sans(13, .footnote, bold: false))
            .foregroundStyle(Color.inkSoft)
            .frame(maxWidth: .infinity)
            // Full size for a finger, without taking more room from the keyboard page.
            .padding(.vertical, -4)
            .sheet(isPresented: $isOpen) { LegalView() }
    }
}
