import SwiftUI

/// The layout of a short question from the bottom of the screen.
struct AskPage<Buttons: View>: View {
    var title: LocalizedStringResource
    var text: LocalizedStringResource
    var strong: LocalizedStringResource?
    @ViewBuilder var buttons: Buttons
    @State private var height: CGFloat = 420

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Title(title, size: 34)
                Say(text)
                if let strong { Text(strong).font(.sans(17)).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true) }
                VStack(spacing: 2) { buttons }.padding(.top, 8)
            }
            .padding(24)
            .padding(.top, 8)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(.white)
        .presentationDetents([.height(height), .large])
        .presentationBackground(.white)
        .presentationCornerRadius(40)
        .preferredColorScheme(.light)
    }
}

struct StopView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let name = model.state.partnerInline
        if model.state.couple?.stage == .together {
            AskPage(title: "Stop sharing\nwith \(name)?",
                    text: "No more photos can be sent either way. Your photos come off their widget the next time it updates. You each keep the photos already on your phone.",
                    strong: model.state.myPlusUntil == nil ? nil : "Plus does not cancel itself. You can do that in your Apple subscriptions.") {
                Button("Stop sharing") { dismiss(); model.stopSharing() }.buttonStyle(BigButton(fill: .stop))
                Button("Cancel") { dismiss() }.buttonStyle(SmallLink())
            }
        } else {
            AskPage(title: "Cancel\nthe invite?", text: "The link will stop working. The photo stays on this \(UIDevice.current.model).") {
                Button("Cancel the invite") { dismiss(); model.stopSharing() }.buttonStyle(BigButton(fill: .stop))
                Button("Keep it") { dismiss() }.buttonStyle(SmallLink())
            }
        }
    }
}

struct BlockView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let name = model.state.partnerInline
        AskPage(title: "Block \(name)?",
                text: "Sharing stops right away, both ways. They can’t join you again, even with a new link. We don’t say that you blocked them.\n\nYou can undo this in Settings.",
                strong: model.state.myPlusUntil == nil ? nil : "Plus does not cancel itself. You can do that in your Apple subscriptions.") {
            Button("Block") { dismiss(); model.block() }.buttonStyle(BigButton(fill: .stop))
            Button("Cancel") { dismiss() }.buttonStyle(SmallLink())
        }
    }
}

struct BlockedView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            PageTop("Blocked people") { dismiss() }
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(model.state.blocked) { person in
                        HStack {
                            Text(person.name).font(.sans(17)).foregroundStyle(Color.ink)
                            Spacer()
                            Button("Unblock") { model.unblock(person) }.font(.sans(16)).foregroundStyle(Color.ink)
                                .padding(.horizontal, 18).frame(minHeight: 44).background(Color.mist, in: Capsule())
                        }
                        .padding(.vertical, 8)
                    }
                    if model.state.blocked.isEmpty { Say("Nobody is blocked.") }
                    Say("Unblocking doesn’t start sharing again. One of you has to send a new invite.").padding(.top, 14)
                }
                .padding(24)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .background(.white)
        .preferredColorScheme(.light)
    }
}

struct ReportView: View {
    var photo: Photo
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var reason: Reason?
    @State private var alsoBlock = true
    @State private var isSent = false
    @State private var failed = false

    /// The raw value goes into the report, so we can read it whatever language the sender uses.
    private enum Reason: String, CaseIterable {
        case sexualOrViolent, bullyingOrThreat, illegal, other

        var words: LocalizedStringResource {
            switch self {
            case .sexualOrViolent: "It’s sexual or violent"
            case .bullyingOrThreat: "It’s bullying or a threat"
            case .illegal: "It’s illegal"
            case .other: "Something else"
            }
        }
    }

    private var canBlock: Bool { photo.space == model.state.couple?.space && model.state.couple?.stage == .together }

    var body: some View {
        if isSent, model.isExample {
            AskPage(title: "That’s how it works", text: "This was the example, so no report was sent. A real one reaches us with the photo, and we act on it within 24 hours.") {
                Button("Done") { dismiss() }.buttonStyle(BigButton())
            }
        } else if isSent {
            AskPage(title: "Report sent", text: "Thank you. We read every report and act within 24 hours. If someone is in danger right now, call your local emergency number.") {
                Button("Done") { dismiss() }.buttonStyle(BigButton())
            }
        } else {
            form
        }
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Title("Report this photo", size: 32).padding(.bottom, 8)
                ForEach(Reason.allCases, id: \.self) { option in
                    Button { reason = option } label: {
                        HStack(spacing: 14) {
                            Image(systemName: reason == option ? "largecircle.fill.circle" : "circle").font(.system(size: 23))
                                .foregroundStyle(reason == option ? Color.ink : Color.inkSoft)
                                .accessibilityHidden(true)
                            Text(option.words).font(.sans(17)).foregroundStyle(Color.ink)
                            Spacer()
                        }
                        .frame(minHeight: 50)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(reason == option ? .isSelected : [])
                    .overlay(alignment: .bottom) { Color.line.frame(height: 1) }
                }
                if canBlock {
                    Toggle(isOn: $alsoBlock) { Text("Also block \(photo.name)").font(.sans(16)).foregroundStyle(Color.ink) }
                        .tint(Color(hex: 0x2FC45A))
                        .padding(14)
                        .background(Color.mist, in: RoundedRectangle(cornerRadius: 20))
                        .padding(.top, 16)
                }
                Say("We’ll get this photo with its words, your reason, and a code from iCloud for each of you. We never get your names or email addresses.")
                    .padding(.vertical, 14)
                if failed { Text("The report didn’t go through. Please check your connection and try again.").font(.sans(15)).foregroundStyle(Color.stop).padding(.bottom, 10) }
                Button(model.isBusy ? "Sending…" : "Send report") {
                    guard let reason else { return }
                    Task {
                        failed = false
                        let sent = await model.report(photo, reason: reason.rawValue, alsoBlock: canBlock && alsoBlock && !model.isExample)
                        model.trouble = nil
                        failed = !sent
                        isSent = sent
                    }
                }
                .buttonStyle(BigButton())
                .disabled(reason == nil || model.isBusy)
                Button("Cancel") { dismiss() }.buttonStyle(SmallLink())
            }
            .padding(24)
            .padding(.top, 8)
        }
        .background(.white)
        .presentationDetents([.large])
        .presentationCornerRadius(40)
        .preferredColorScheme(.light)
    }
}

struct ContactView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 0) {
            PageTop("Contact us") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Say("Questions, problems or something that worried you. A person reads every message.").padding(.bottom, 10)
                    Button { if let url = URL(string: "mailto:" + AppInfo.contactAddress) { openURL(url) } } label: { card("envelope", "Email us", "\(AppInfo.contactAddress)") }
                    card("flag", "Report a photo", "Open the photo, then tap Report this photo")
                    Button { if let url = URL(string: AppInfo.helpPage) { openURL(url) } } label: { card("questionmark.circle", "Help page", "Answers to common questions") }
                    Button { if let url = URL(string: AppInfo.privacyPage) { openURL(url) } } label: { card("lock", "Privacy page", "What the app keeps, and where") }
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .background(.white)
        .preferredColorScheme(.light)
    }

    private func card(_ icon: String, _ title: LocalizedStringResource, _ detail: LocalizedStringResource) -> some View {
        HStack(spacing: 16) {
            Image(systemName: icon).font(.system(size: 24, weight: .semibold)).frame(width: 32).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.sans(18, .headline))
                Text(detail).font(.sans(15.5, .callout, bold: false)).foregroundStyle(Color.inkSoft).multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.ink)
        .padding(18)
        .background(Color.mist, in: RoundedRectangle(cornerRadius: 26))
    }
}

struct ContactButton: View {
    @State private var isOpen = false

    var body: some View {
        Button("Contact us") { isOpen = true }.buttonStyle(BigButton()).sheet(isPresented: $isOpen) { ContactView() }
    }
}

struct LegalView: View {
    @Environment(\.dismiss) private var dismiss

    private let parts: [(title: LocalizedStringResource, text: LocalizedStringResource?)] = [
        ("Privacy", nil),
        ("Where your photos go", "Your photos go through Apple’s iCloud, in a private space shared by the two of you. We run no server and can’t see them. Each phone keeps its own copy. Older copies are cleared from iCloud once both phones have them."),
        ("What the other person sees", "Your first name, the photos, words and hearts you send, the time you sent them, the date you’ve been together since, and your time zone. Never your exact location. Location and camera details are removed from every photo before it is sent."),
        ("What we get", "Nothing, unless you report a photo. A report sends us that photo with its words, your reason, and a code from iCloud for each of you. We use it only to act on the report, and delete it when that is done, unless the law says we must keep it. If we close an account to this app, we keep a scrambled code for it so it stays closed."),
        ("What we don’t do", "No ads, no tracking, no selling data, no account."),
        ("Sensitive photos", "If you turned on Apple’s Sensitive Content Warning, your phone checks new photos by itself and covers any that may contain nudity. The result never leaves your phone."),
        ("Copying and deleting your data", "You can save a copy of all your photos, or delete them all, under Settings or All photos. Both are free, with or without a partner. Deleting a photo takes it off both phones, unless one of you saved it to Photos. Stopping sharing removes everything from the shared space in iCloud. Deleting the app removes the photos on this device."),
        ("Terms", nil),
        ("Be decent", "You must be allowed by law to share what you send. Nudity, threats, bullying, hate and anything illegal are not allowed. There is no tolerance for abuse, and none for sexual content involving anyone under 18, which we report to the authorities."),
        ("Reports and closed accounts", "Anyone can report a photo or block the other person at any time. We read every report and act on it within 24 hours. If it shows abuse, we close the sender’s Apple account to this app. That stops it from sending or receiving here on any phone."),
        ("Plus", "Plus is a subscription, by the month or the year, charged to your Apple account. It renews until you cancel at least a day before the period ends, in your Apple subscriptions. One payment covers both people while you share. If you stop sharing, it stays with the person who paid."),
        ("What we can’t promise", "Apple decides how often widgets change, so a new photo can take a while to show up there. Opening the app always gets it."),
    ]

    var body: some View {
        VStack(spacing: 0) {
            PageTop("Privacy and terms") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(parts.indices, id: \.self) { index in
                        let part = parts[index]
                        if part.text == nil { Title(part.title, size: 28).padding(.top, 12) }
                        if let text = part.text {
                            Text(part.title).font(.sans(18, .headline)).foregroundStyle(Color.ink).padding(.top, 10).accessibilityAddTraits(.isHeader)
                            Say(text)
                        }
                    }
                    Link(destination: AppInfo.termsPage) { Text("Full terms on our website").fingerSized() }.font(.sans(16, .callout)).foregroundStyle(Color.ink)
                    Link(destination: AppInfo.appleTerms) { Text("Apple’s standard terms also apply").fingerSized() }.font(.sans(16, .callout)).foregroundStyle(Color.ink)
                    Text("The example partner’s photos are by 2benny, Noam, Jemima & Lila, Petra Bensted and Hugo A. Quintero G. on Flickr, cropped or retouched, used under CC BY 2.0.").font(.sans(14, .footnote, bold: false)).foregroundStyle(Color.inkSoft)
                    Text("The typeface is Instrument Sans, used under the SIL Open Font License.").font(.sans(14, .footnote, bold: false)).foregroundStyle(Color.inkSoft)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
        }
        .background(.white)
        .preferredColorScheme(.light)
    }
}
