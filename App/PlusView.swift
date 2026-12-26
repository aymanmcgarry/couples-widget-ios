import StoreKit
import SwiftUI

/// The offer. Opens when someone taps a Plus feature or finds it in Settings, and once by itself (`AppModel.showOfferOnce`).
struct PlusView: View {
    /// Opened by picking a frame, so frames come first.
    var isAboutFrames = false
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var plan = PlusStore.Plan.yearly
    @State private var note: String?
    @State private var isReadingTerms = false
    @State private var isAddingWidget = false
    @State private var isSeeingNew = false
    @State private var isManaging = false
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        if model.hasPlus { owned } else { offer }
    }


    private var closeButton: some View {
        HStack {
            Spacer()
            Button { dismiss() } label: { Image(systemName: "xmark") }.buttonStyle(GlassButton()).accessibilityLabel("Close")
        }
    }

    private var offer: some View {
        SkyPage(left: SkyHalf(face: model.state.partnerIsLeft ? model.state.faces.partner : model.state.faces.me, isDay: true),
                right: SkyHalf(face: model.state.partnerIsLeft ? model.state.faces.me : model.state.faces.partner, isDay: false), fill: 0.76) {
            closeButton
        } content: {
            Title(isAboutFrames ? "New each month" : "See both of you,\nside by side", size: 32)
            VStack(alignment: .leading, spacing: 10) {
                if isAboutFrames { benefit("1 new photo frame and 10 new photo ideas every month") }
                benefit("Side by side, large and Lock Screen widgets")
                benefit("Every photo open, not just the last \(Limits.freePhotos)")
                benefit("Old favorites come back on quiet days")
                if !isAboutFrames { benefit("1 new photo frame and 10 new photo ideas every month") }
            }
            .padding(.top, 12)
            Button { isSeeingNew = true } label: { Text("See the newest frame and ideas").fingerSized() }
                .font(.sans(16, .callout)).foregroundStyle(Color.sky).multilineTextAlignment(.leading)
            if model.plus.products.isEmpty {
                if model.plus.couldNotLoad {
                    Say("Prices couldn’t load. Check your connection.").padding(.top, 18)
                    Button("Try again") { Task { await model.plus.load() } }.buttonStyle(BigButton()).padding(.top, 10)
                } else {
                    ProgressView().tint(.ink).frame(maxWidth: .infinity).padding(.vertical, 40)
                }
            } else {
                Group {
                    if textSize.isAccessibilitySize { VStack(spacing: 10) { plans } } else {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 10) { plans }
                            VStack(spacing: 10) { plans }
                        }
                    }
                }
                .padding(.top, 6)
                Button(subscribe) { Task { await buy() } }
                    .buttonStyle(BigButton())
                    .disabled(model.plus.isBuying)
                    .padding(.top, 12)
            }
            Text(note ?? renewal)
                .font(.sans(14, .footnote, bold: false))
                .foregroundStyle(note == nil ? Color.inkSoft : Color.stop)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 22) { smallPrint }
                VStack(spacing: 0) { smallPrint }
            }
            .font(.sans(15, .callout))
            .foregroundStyle(Color.ink)
            .frame(maxWidth: .infinity, minHeight: 44)
        }
        .task(id: model.plus.products.isEmpty) { if !model.plus.products.isEmpty { model.offerWasSeen() } }
        .sheet(isPresented: $isReadingTerms) { LegalView() }
        .sheet(isPresented: $isSeeingNew) { NewView(offersPlus: false) }
    }

    @ViewBuilder private var smallPrint: some View {
        Button { Task { if await !model.plus.restore() { note = String(localized: "No Plus purchase was found for this Apple account.") } } } label: { Text("Restore").fingerSized() }
        Link(destination: AppInfo.appleTerms) { Text("Terms").fingerSized() }
        Button { isReadingTerms = true } label: { Text("Privacy").fingerSized() }
    }

    @ViewBuilder private var plans: some View {
        ForEach(PlusStore.Plan.allCases, id: \.self) { option in
            if let product = model.plus.products[option] {
                Button { plan = option } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(product.displayPrice).font(.sans(24, .title2))
                        Text(option == .yearly ? "a year, for both" : "a month, for both").font(.sans(15, .callout, bold: false))
                    }
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: !textSize.isAccessibilitySize, vertical: true)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(plan == option ? Color.ink : .line, lineWidth: plan == option ? 3 : 2) }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(plan == option ? .isSelected : [])
            }
        }
    }

    private var subscribe: String {
        let price = model.plus.products[plan]?.displayPrice ?? ""
        return plan == .yearly ? String(localized: "Subscribe for \(price) a year") : String(localized: "Subscribe for \(price) a month")
    }

    private var renewal: String {
        guard let product = model.plus.products[.yearly] else { return String(localized: "One payment covers both people.") }
        return plan == .yearly
            ? String(localized: "\(product.displayPrice) every year until you cancel in your Apple subscriptions. One payment covers both people.")
            : String(localized: "\(product.displayPrice) every month until you cancel in your Apple subscriptions. One payment covers both people.")
    }

    private func benefit(_ text: LocalizedStringResource) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).accessibilityHidden(true)
            Text(text).font(.sans(17, .body)).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Color.ink)
    }

    private func buy() async {
        note = nil
        switch await model.plus.buy(plan) {
        case .bought, .cancelled: break
        case .waiting: note = String(localized: "This purchase is waiting for approval. Plus turns on as soon as it’s approved.")
        case .failed: note = String(localized: "The purchase didn’t go through. You weren’t charged.")
        }
    }

    private var owned: some View {
        let halves = model.state.halves(at: TimeWords(now: .now, here: .current))
        let mine = model.state.myPlusUntil != nil
        return SkyPage(left: halves.left, right: halves.right, fill: 0.76) { closeButton } content: {
            if model.state.couple?.stage == .together {
                Title("On for you.\nOn for \(model.state.partnerInline).")
                Say(mine ? "Your older photos are open now. \(model.state.partnerName)’s phone switches on by itself."
                         : "\(model.state.partnerName) has Plus, and it covers you too. Your older photos are open.").padding(.top, 12)
            } else {
                Title("Plus is on")
                Say("It covers your person too, as soon as they join.").padding(.top, 12)
            }
            Button("Add the wide widget") { isAddingWidget = true }.buttonStyle(BigButton()).padding(.top, 22)
            Button("See the newest frame and ideas") { isSeeingNew = true }.buttonStyle(SmallLink())
            if mine { Button("Manage subscription") { isManaging = true }.buttonStyle(SmallLink()) }
            Button("Done") { dismiss() }.buttonStyle(SmallLink())
        }
        .fullScreenCover(isPresented: $isAddingWidget) { WidgetGuideView() }
        .sheet(isPresented: $isSeeingNew) { NewView(offersPlus: false) }
        .manageSubscriptionsSheet(isPresented: $isManaging)
    }
}
