import StoreKit
import SwiftUI

struct SettingsView: View {
    private enum Page: String, Identifiable {
        case plus, widget, contact, legal, stop, block, faces, blocked, new, photos, together
        var id: String { rawValue }
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var page: Page?
    @State private var isRenaming = false
    @State private var name = ""
    @State private var restoreNote: String?
    @State private var isManaging = false

    var body: some View {
        let state = model.state
        let halves = state.halves(at: TimeWords(now: AppClock.now, here: .current))
        let together = state.couple?.stage == .together
        VStack(spacing: 0) {
            PageTop("Settings") { dismiss() }
            ScrollView {
                VStack(spacing: 0) {
                    FaceToFace(left: halves.left, right: halves.right, fill: 0.86)
                        .frame(height: 132)
                        .clipShape(RoundedRectangle(cornerRadius: 32))
                        .padding(.horizontal, -8)
                        .padding(.bottom, 8)
                    if let couple = state.couple {
                        row("Your name", couple.me.name) { name = couple.me.name; isRenaming = true }
                    }
                    if together {
                        row("Together since", state.couple?.since.flatMap { Together.date($0, in: .current) }?.formatted(date: .abbreviated, time: .omitted) ?? String(localized: "Add a date")) { page = .together }
                    }
                    row("Your two faces") { page = .faces }
                    row("Plus", model.hasPlus ? (together ? String(localized: "Both of you") : String(localized: "On")) : "") { page = .plus }
                    row("New each month") { page = .new }
                    row("Notifications", model.alertsAreOn ? String(localized: "On") : String(localized: "Off")) { Task { await openAlerts() } }
                    if model.hasPlus {
                        Toggle(isOn: Binding(get: { state.replay }, set: { model.setReplay($0) })) { Text("Replay old photos").font(.sans(17)) }
                            .tint(.sky)
                            .padding(.vertical, 10)
                            .frame(minHeight: 51)
                            .overlay(alignment: .bottom) { Color.line.frame(height: 1) }
                    }
                    row("How to add the widget") { page = .widget }
                    if state.myPlusUntil != nil { row("Manage subscription") { isManaging = true } }
                    row("Restore purchase") {
                        Task { restoreNote = await model.plus.restore() ? String(localized: "Plus is on.") : String(localized: "No Plus purchase was found for this Apple account.") }
                    }
                    if !state.photos.isEmpty { row("Copy or delete all photos") { page = .photos } }
                    row("Send feedback") { sendFeedback() }
                    row("Contact us") { page = .contact }
                    row("Privacy and terms") { page = .legal }
                    if !state.blocked.isEmpty { row("Blocked people", "\(state.blocked.count)") { page = .blocked } }
                    if state.couple != nil {
                        row(together ? "Stop sharing" : "Cancel the invite", color: .stop) { page = .stop }
                    }
                    if together { row("Block \(state.partnerInline)", color: .stop) { page = .block } }
                }
                .foregroundStyle(Color.ink)
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
            }
        }
        .background(.white)
        .preferredColorScheme(.light)
        .manageSubscriptionsSheet(isPresented: $isManaging)
        .fullScreenCover(item: Binding(get: { page.flatMap { [.plus, .widget].contains($0) ? $0 : nil } }, set: { page = $0 })) { page in
            if page == .plus { PlusView() } else { WidgetGuideView() }
        }
        .sheet(item: Binding(get: { page.flatMap { [.plus, .widget].contains($0) ? nil : $0 } }, set: { page = $0 })) { page in
            switch page {
            case .contact: ContactView()
            case .faces: FacesView()
            case .blocked: BlockedView()
            case .new: NewView()
            case .stop: StopView()
            case .photos: YourPhotosView()
            case .together: TogetherView()
            case .block: BlockView()
            default: LegalView()
            }
        }
        .alert("Your name", isPresented: $isRenaming) {
            let look = UIApplication.shared.questionLook
            TextField("First name", text: $name)
                // On iOS 26 the question is dark gray, but the typed text would be black, as on this white page.
                .foregroundStyle(look == .dark ? Color.white : .black)
                .environment(\.colorScheme, look)
                // On iOS 26, typed text can't be seen at all when the app runs right to left, unless it is centered.
                .multilineTextAlignment(Writing.isArabic ? .center : .leading)
            Button("Save") { model.rename(name) }
            Button("Cancel", role: .cancel) {}
        } message: { Text("Your person sees this with your photos.") }
        .alert(restoreNote ?? "", isPresented: Binding(get: { restoreNote != nil }, set: { if !$0 { restoreNote = nil } })) { Button("OK") {} }
    }

    /// Opens an email to us. Without a mail app, the contact page shows the address.
    private func sendFeedback() {
        guard let url = URL(string: "mailto:\(AppInfo.contactAddress)?subject=\(AppInfo.name)%20feedback") else { return }
        UIApplication.shared.open(url) { if !$0 { page = .contact } }
    }

    private func openAlerts() async {
        if model.alertsAreOn, let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            await UIApplication.shared.open(url)
        } else {
            await model.askForAlerts()
        }
    }

    private func row(_ title: LocalizedStringResource, _ value: String = "", color: Color = .ink, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            let detail = Text(value).font(.sans(17, .body, bold: false)).foregroundStyle(Color.inkSoft).lineLimit(1)
            ViewThatFits(in: .horizontal) {
                HStack { Text(title).lineLimit(1); Spacer(); detail }
                VStack(alignment: .leading) { Text(title).multilineTextAlignment(.leading); if !value.isEmpty { detail } }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .font(.sans(17))
            .foregroundStyle(color)
            .padding(.vertical, 10)
            .frame(minHeight: 51)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) { Color.line.frame(height: 1) }
    }
}

/// A title with a close button.
struct PageTop: View {
    var title: LocalizedStringResource
    var close: () -> Void
    init(_ title: LocalizedStringResource, close: @escaping () -> Void) { self.title = title; self.close = close }

    var body: some View {
        HStack {
            Title(title, size: 34)
            Spacer()
            Button(action: close) { Image(systemName: "xmark").font(.system(size: 21, weight: .bold)).foregroundStyle(Color.ink).frame(width: 44, height: 44) }
                .accessibilityLabel("Close")
        }
        .padding(.leading, 24)
        .padding(.trailing, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: 640)
        .besideWindowButtons()
    }
}

/// Lets every couple look like themselves.
struct FacesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let state = model.state
        let halves = state.halves(at: TimeWords(now: AppClock.now, here: .current))
        VStack(spacing: 0) {
            PageTop("Your two faces") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    FaceToFace(left: halves.left.missing(false), right: halves.right.missing(false), fill: 0.84)
                        .frame(height: 220).clipShape(RoundedRectangle(cornerRadius: 32))
                    choice(String(localized: "You"), state.faces.me) { model.setFaces(Faces(me: $0, partner: state.faces.partner)) }
                    choice(state.partnerName, state.faces.partner) { model.setFaces(Faces(me: state.faces.me, partner: $0)) }
                    Say("Only changes the drawing on this \(UIDevice.current.model).")
                }
                .padding(24)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .background(.white)
    }

    private func choice(_ title: String, _ value: Faces.Face, set: @escaping (Faces.Face) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.sans(17)).foregroundStyle(Color.ink)
            Picker(title, selection: Binding(get: { value }, set: set)) {
                Text("Man").tag(Faces.Face.man)
                Text("Woman").tag(Faces.Face.woman)
            }
            .pickerStyle(.segmented)
            .environment(\.colorScheme, .light)
        }
    }
}

private extension UIApplication {
    /// How Apple draws a question on top of a white page. Since iOS 27 it matches the page, before that the page under everything else.
    var questionLook: ColorScheme {
        if #available(iOS 27, *) { return .light }
        let window = connectedScenes.compactMap { $0 as? UIWindowScene }.compactMap(\.keyWindow).first
        return window?.traitCollection.userInterfaceStyle == .dark ? .dark : .light
    }
}
