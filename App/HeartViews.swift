import SwiftUI

/// On a photo from the partner: one tap gives a heart, another takes it back.
/// On our own photo it only shows, once theirs has arrived. It never says that someone has seen a photo or a heart.
struct HeartOnPhoto: View {
    var photo: Photo
    @Environment(AppModel.self) private var model

    var body: some View {
        let photo = model.current(photo)
        let isOn = photo.heartedAt != nil
        if model.state.canHeart(photo) {
            Button { model.toggleHeart(photo) } label: { icon(isOn) }
                .buttonStyle(.plain)
                .sensoryFeedback(.success, trigger: isOn) { _, new in new }
                .accessibilityLabel(isOn ? "Take the heart back" : "Send a heart")
        } else if isOn {
            icon(true).accessibilityElement().accessibilityLabel("With a heart")
        }
    }

    private func icon(_ isOn: Bool) -> some View {
        Image(systemName: isOn ? "heart.fill" : "heart")
            .font(.system(size: 21, weight: .bold))
            .foregroundStyle(isOn ? Color.stop : .white)
            .symbolEffect(.bounce, value: isOn)
            .frame(width: 46, height: 46)
            .background(isOn ? Color.white : Color.ink.opacity(0.42), in: Circle())
            .contentShape(Circle())
    }
}

/// The small one in the album.
struct HeartBadge: View {
    var body: some View {
        Image(systemName: "heart.fill")
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(Color.stop)
            .frame(width: 28, height: 28)
            .background(.white, in: Circle())
            .accessibilityLabel("With a heart")
    }
}
