#if os(iOS)
import PhotosUI
#endif
import SwiftUI
import UniformTypeIdentifiers

/// The photo and the ways to change it: a file on the Mac, the photo library on
/// iPhone, or one dropped onto the circle. Each opens in the circle to place.
struct PhotoField: View {
    let name: String
    @Binding var photo: ProfilePicture?

    private struct Placing: Identifiable {
        let id = UUID()
        let source: CGImage
        let crop: PhotoCrop
    }

    #if os(macOS)
    @State private var isChoosingFile = false
    @State private var needsPermission = false
    #else
    @State private var isPicking = false
    @State private var picked: PhotosPickerItem?
    #endif
    @State private var isTargeted = false
    @State private var placing: Placing?
    /// The load that counts. A newer one takes over.
    @State private var loading: UUID?
    @State private var failed = false

    var body: some View {
        HStack(spacing: 18) {
            avatar
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Button(photo == nil ? "Choose a photo" : "Change", action: choose)
                    if photo != nil { Button("Adjust", action: adjust) }
                }
                .buttonStyle(OutlineButtonStyle(isSmall: true))
                if photo != nil {
                    Button("Remove photo") {
                        photo = nil
                        failed = false
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.tealLabel)
                }
                if failed { note("That couldn't be opened as a photo. Try another.") }
                #if os(macOS)
                if needsPermission {
                    note("Lifeform can't open files yet. In Xcode, select the Lifeform target, then Signing & Capabilities. Under App Sandbox, set User Selected File to Read Only and run it again.")
                } else if photo == nil && !failed {
                    note("Or drop one onto the circle.")
                }
                #endif
            }
        }
        #if os(macOS)
        .fileImporter(isPresented: $isChoosingFile, allowedContentTypes: [.image]) { result in
            guard case .success(let url) = result else { return }
            load { ProfilePhoto.open(url) }
        }
        #else
        .photosPicker(isPresented: $isPicking, selection: $picked, matching: .images)
        .onChange(of: picked) { _, item in
            guard let item else { return }
            picked = nil
            load {
                guard let data = try? await item.loadTransferable(type: Data.self) else { return nil }
                return ProfilePhoto.open(data)
            }
        }
        #endif
        .sheet(item: $placing) { placing in
            PhotoCropView(source: placing.source, crop: placing.crop) { photo = $0 }
        }
    }

    private var avatar: some View {
        Avatar(name: name, photo: photo?.image, size: 88)
            .overlay {
                Circle().strokeBorder(isTargeted ? Theme.tealLabel : Color.clear, lineWidth: 3)
            }
            .overlay { if loading != nil { ProgressView() } }
            .scaleEffect(isTargeted ? 1.05 : 1)
            .animation(.easeInOut(duration: 0.15), value: isTargeted)
            .contentShape(Circle())
            .onDrop(of: [.fileURL, .image], isTargeted: $isTargeted, perform: drop)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.lfCaption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func choose() {
        #if os(macOS)
        // Finder's own panel. Without the permission it can't show, so say so.
        if FilePermission.isGranted { isChoosingFile = true } else { needsPermission = true }
        #else
        isPicking = true
        #endif
    }

    private func adjust() {
        guard let photo else { return }
        if let source = photo.source ?? ProfileStore.shared.loadSource() {
            placing = Placing(source: source, crop: photo.crop)
        } else {
            placing = Placing(source: photo.image, crop: PhotoCrop())
        }
    }

    private func drop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        load { await provider.photo() }
        return true
    }

    /// Opens a photo, then shows it in the circle to place.
    private func load(_ open: @escaping () async -> CGImage?) {
        let id = UUID()
        loading = id
        failed = false
        Task { @MainActor in
            let source = await open()
            // Lets the panel or picker finish closing first.
            try? await Task.sleep(for: .seconds(0.4))
            guard loading == id else { return }
            loading = nil
            if let source {
                placing = Placing(source: source, crop: PhotoCrop())
            } else {
                failed = true
            }
        }
    }
}

extension NSItemProvider {
    /// A dropped photo: a file from Finder, or a picture from another app.
    func photo() async -> CGImage? {
        if hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            let image: CGImage? = await withCheckedContinuation { continuation in
                _ = loadObject(ofClass: URL.self) { url, _ in
                    // Read here, while the drop still lets the app open it.
                    continuation.resume(returning: url.flatMap { ProfilePhoto.open($0) })
                }
            }
            if let image { return image }
        }
        guard hasItemConformingToTypeIdentifier(UTType.image.identifier) else { return nil }
        return await withCheckedContinuation { continuation in
            _ = loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                continuation.resume(returning: data.flatMap { ProfilePhoto.open($0) })
            }
        }
    }
}
