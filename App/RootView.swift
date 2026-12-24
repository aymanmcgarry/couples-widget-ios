import SwiftUI

/// Picks the screen that fits where the two of them are.
struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        screen
            .tint(.ink)
            .fullScreenCover(item: $model.sheet) { sheet in
                SheetView(sheet: sheet).environment(model).modifier(TroubleAlert(isInSheet: true))
            }
            .modifier(TroubleAlert(isInSheet: false))
    }

    @ViewBuilder private var screen: some View {
        if model.state.isBarred {
            TroublePage(icon: "hand.raised", title: "This account can’t share photos",
                        text: "We received a report about photos sent from this Apple account and closed it, as our terms explain. If you think that’s a mistake, contact us.") {
                ContactButton()
            }
        } else if let invitation = model.invitation {
            JoinView(invitation: invitation)
        } else if let photo = model.firstPhoto {
            FirstPhotoView(photo: photo)
        } else if let couple = model.state.couple {
            switch couple.stage {
            case .inviting where !model.inviteWasShown: InviteView()
            case .inviting: WaitingView()
            case .together: MainView()
            case .ended: EndedView()
            }
        } else if model.isLookingForInvite {
            FindMessageView()
        } else {
            IntroView()
        }
    }
}

private struct SheetView: View {
    var sheet: AppModel.Sheet

    var body: some View {
        switch sheet {
        case .compose: ComposeView()
        case .plus: PlusView()
        case .settings: SettingsView()
        case .album: AlbumView()
        case .widgetGuide: WidgetGuideView()
        case .together: TogetherView()
        case .photo(let photo): PhotoView(photo: photo)
        case .pair(let pair): HourPairView(pair: pair)
        }
    }
}

/// Shows problems on top of whatever is open.
struct TroubleAlert: ViewModifier {
    @Environment(AppModel.self) private var model
    var isInSheet: Bool

    func body(content: Content) -> some View {
        let isMine = (model.sheet != nil) == isInSheet
        content
            .fullScreenCover(item: Binding(
                get: { isMine && model.trouble.map(isPage) == true ? model.trouble : nil },
                set: { if $0 == nil { model.trouble = nil } }
            )) { TroubleView(trouble: $0).environment(model) }
            .alert(title, isPresented: Binding(
                get: { isMine && model.trouble.map { !isPage($0) } == true },
                set: { if !$0 { model.trouble = nil } }
            )) {
                if case .blockedPerson(let person) = model.trouble { Button("Unblock") { model.unblock(person) } }
                Button("OK", role: .cancel) {}
            } message: { Text(message) }
    }

    private func isPage(_ trouble: AppModel.Trouble) -> Bool { trouble == .noAccount || trouble == .linkUsed }

    private var title: String {
        switch model.trouble {
        case .ownLink: String(localized: "This link is for them")
        case .alreadySharing: String(localized: "You’re already sharing")
        case .blockedPerson: String(localized: "You blocked this person")
        case .refused: String(localized: "Sharing was stopped")
        default: String(localized: "That didn’t work")
        }
    }

    private var message: String {
        switch model.trouble {
        case .ownLink: String(localized: "Send it to your person. It opens your photo on their phone.")
        case .alreadySharing: String(localized: "\(AppInfo.name) is for two people. To join someone else, stop sharing with \(model.state.partnerInline) in Settings first.")
        case .blockedPerson(let person): String(localized: "This invite is from \(person.name). To join, unblock them and then tap the link again.")
        case .refused: String(localized: "Someone you blocked used your invite, so it was turned off. Nothing was shared.")
        case .failed(let text): text
        default: ""
        }
    }
}

struct TroubleView: View {
    var trouble: AppModel.Trouble
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL

    var body: some View {
        if trouble == .noAccount {
            TroublePage(icon: "icloud", title: "Sign in to\niCloud first",
                        text: "Your photos travel through Apple’s iCloud, not our servers. That’s why there is no account to make.") {
                Button("Open Settings") { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }.buttonStyle(BigButton())
                Button("Not now") { model.trouble = nil }.buttonStyle(SmallLink())
            }
        } else {
            TroublePage(icon: "link", title: "This link was\nalready used",
                        text: "Each invite works for one person, once. Ask for a new one and it will work right away.") {
                ShareLink(item: String(localized: "That link was already used. Can you send me a new one?")) { Text("Ask for a new link") }.buttonStyle(BigButton())
                Button("Close") { model.trouble = nil }.buttonStyle(SmallLink())
            }
        }
    }
}
