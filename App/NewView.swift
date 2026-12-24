import SwiftUI

/// The frames and ideas Plus has added so far. Only what this version contains.
struct NewView: View {
    /// Off when this was opened from the offer itself.
    var offersPlus = true
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var isSeeingPlus = false
    @State private var opened: String?

    var body: some View {
        VStack(spacing: 0) {
            PageTop("New each month") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Say("Every month, an app update adds 1 photo frame and 10 photo ideas to Plus. You can use them for as long as you have Plus. Photos you already sent keep their frames.")
                    ForEach(Monthly.sets) { set in
                        if set.id == Monthly.sets.first?.id { heading("Newest") }
                        if set.id == Monthly.sets.dropFirst().first?.id { heading("Earlier") }
                        card(set)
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

    private func card(_ set: MonthlySet) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { picture(set); words(set).frame(minWidth: 150, maxWidth: .infinity, alignment: .leading) }
                VStack(alignment: .leading, spacing: 12) { picture(set); words(set) }
            }
            .accessibilityElement(children: .combine)
            if model.hasPlus {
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
            .overlay { FrameView(set.frame) }
            .frame(width: 104, height: 104)
            .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func words(_ set: MonthlySet) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(set.title) frame").font(.sans(18, .headline)).foregroundStyle(Color.ink)
            Text("\(set.ideas.count) ideas: \(set.theme)").font(.sans(15, .callout, bold: false)).foregroundStyle(Color.ink)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
