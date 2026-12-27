import SwiftUI

/// Everyone can take all their photos with them, or delete them all. Free, with or without a partner.
struct YourPhotosView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var copy: URL?
    @State private var isCopying = false
    @State private var couldNotCopy = false
    @State private var isDeleting = false

    var body: some View {
        let state = model.state
        let hasCovered = state.photos.contains { $0.check == .covered || $0.check == .waiting }
        VStack(spacing: 0) {
            PageTop("Your photos") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Say("Save a copy of every photo, yours and theirs, with the words, hearts and times. It’s one file you can keep in Files or send anywhere. Free, always.")
                    if hasCovered { Say("Covered photos are left out until you choose to see them.") }
                    Button(isCopying ? "Copying…" : "Save a copy of all photos") { Task { await makeCopy() } }
                        .buttonStyle(BigButton())
                        .disabled(isCopying)
                    Button("Delete all photos", role: .destructive) { isDeleting = true }
                        .buttonStyle(BigButton(fill: .mist, text: .stop))
                        .disabled(isCopying)
                }
                .padding(24)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .background(.white)
        .preferredColorScheme(.light)
        .sheet(isPresented: Binding(get: { copy != nil }, set: { if !$0 { forget() } })) {
            if let copy { ShareSheet(file: copy) { _ in forget() } }
        }
        .alert("The copy couldn’t be made", isPresented: $couldNotCopy) { Button("OK") {} } message: { Text("Your iPhone may be out of space. Nothing was changed.") }
        .alert("Delete all photos?", isPresented: $isDeleting) {
            Button("Delete all photos", role: .destructive) { model.deleteAllPhotos(); dismiss() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(state.couple?.stage == .together
                 ? "This can’t be undone. Photos you two share now come off both phones, unless one of you already saved them."
                 : "This can’t be undone. They come off this \(UIDevice.current.model), unless you already saved them.")
        }
    }

    private func makeCopy() async {
        isCopying = true
        defer { isCopying = false }
        let photos = model.state.photos, since = model.state.couple?.since, store = model.store
        // Arabic wraps the name in invisible marks, which don’t belong in a file name.
        let name = String(localized: "\(AppInfo.name) photos").filter { !"\u{2068}\u{2069}".contains($0) }
        copy = await Task.detached { try? zip(photos, since, store, name: name) }.value
        couldNotCopy = copy == nil
    }

    private func forget() {
        if let copy { try? FileManager.default.removeItem(at: copy.deletingLastPathComponent()) }
        copy = nil
    }
}

/// iOS makes the zip file itself when asked for a folder in a form that can be uploaded.
private func zip(_ photos: [Photo], _ since: String?, _ store: Store, name: String) throws -> URL {
    let place = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let folder = place.appending(path: name), file = place.appending(path: name + ".zip")
    do {
        _ = try Export.copy(photos, since: since, from: store, to: folder)
        var problem: NSError?, failure: (any Error)?
        NSFileCoordinator().coordinate(readingItemAt: folder, options: .forUploading, error: &problem) { made in
            do { try FileManager.default.moveItem(at: made, to: file) } catch { failure = error }
        }
        if let error = problem ?? failure { throw error }
        try? FileManager.default.removeItem(at: folder)
        return file
    } catch {
        try? FileManager.default.removeItem(at: place)
        throw error
    }
}
