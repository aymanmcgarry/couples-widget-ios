import SwiftUI

/// What Plus added this month, what is coming, and what came before.
struct NewView: View {
    /// Off when this was opened from the offer itself.
    var offersPlus = true
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var isSeeingPlus = false
    @State private var opened: Int?

    var body: some View {
        let out = Monthly.out(at: .now, in: .current), coming = Monthly.coming(at: .now, in: .current)
        VStack(spacing: 0) {
            PageTop("New each month") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Say("Every month, Plus adds 1 photo frame and 10 photo ideas. You can use them for as long as you have Plus. Photos you already sent keep their frames.")
                    if let latest = out.first {
                        heading("New this month")
                        card(latest, isOut: true)
                    }
                    if !coming.isEmpty {
                        heading("Coming")
                        ForEach(coming) { card($0, isOut: false) }
                    }
                    if out.count > 1 {
                        heading("Earlier")
                        ForEach(out.dropFirst()) { card($0, isOut: true) }
                    }
                    if offersPlus, !model.hasPlus { Button("See Plus") { isSeeingPlus = true }.buttonStyle(BigButton()).padding(.top, 12) }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 32)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .background(.white)
        .preferredColorScheme(.light)
        .fullScreenCover(isPresented: $isSeeingPlus) { PlusView() }
    }

    private func heading(_ text: LocalizedStringResource) -> some View {
        Title(text, size: 24).padding(.top, 14)
    }

    private func card(_ set: MonthlySet, isOut: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { picture(set); words(set).frame(minWidth: 150, maxWidth: .infinity, alignment: .leading) }
                VStack(alignment: .leading, spacing: 12) { picture(set); words(set) }
            }
            .accessibilityElement(children: .combine)
            if isOut, model.hasPlus {
                Button(opened == set.id ? "Hide the ideas" : "See the ideas") { opened = opened == set.id ? nil : set.id }.buttonStyle(SmallLink())
                if opened == set.id {
                    ForEach(set.ideas, id: \.self) { Text($0).font(.sans(16, .callout, bold: false)).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true) }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.mist, in: RoundedRectangle(cornerRadius: 26))
    }

    private func picture(_ set: MonthlySet) -> some View {
        FaceToFace(left: SkyHalf(face: model.state.faces.me, isDay: true), right: SkyHalf(face: model.state.faces.partner, isDay: false), fill: 0.8)
            .overlay { FrameView(frame: set.frame) }
            .frame(width: 104, height: 104)
            .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func words(_ set: MonthlySet) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(set.name(now: .now, zone: .current)).font(.sans(15, .callout, bold: false)).foregroundStyle(Color.inkSoft)
            Text("\(set.frame.title) frame").font(.sans(18, .headline)).foregroundStyle(Color.ink)
            Text("\(set.ideas.count) ideas: \(set.theme)").font(.sans(15, .callout, bold: false)).foregroundStyle(Color.ink)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
