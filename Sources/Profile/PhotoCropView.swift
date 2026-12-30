import SwiftUI

/// Moves and zooms a photo behind a circle, until the right part is inside.
struct PhotoCropView: View {
    let source: CGImage
    let use: (ProfilePicture) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var crop: PhotoCrop
    @State private var dragStart: PhotoCrop?
    @State private var zoomStart: Double?

    private let canvas: CGFloat = 320
    private let circle: CGFloat = 280

    init(source: CGImage, crop: PhotoCrop, use: @escaping (ProfilePicture) -> Void) {
        self.source = source
        self.use = use
        _crop = State(initialValue: crop)
    }

    private var size: CGSize { CGSize(width: source.width, height: source.height) }

    /// The whole photo's size on screen at this zoom.
    private var shown: CGSize {
        let scale = circle / crop.side(in: size)
        return CGSize(width: size.width * scale, height: size.height * scale)
    }

    var body: some View {
        VStack(spacing: 20) {
            Text("Place your photo")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
            photo
            zoomSlider
            Text(hint)
                .font(.lfCaption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 10) {
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(OutlineButtonStyle(isSmall: true))
                    .keyboardShortcut(.cancelAction)
                Button("Use photo", action: save)
                    .buttonStyle(InkButtonStyle(isSmall: true))
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(maxWidth: 400)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Paper())
        .tint(Theme.tealLabel)
        .interactiveDismissDisabled()
        #if os(macOS)
        .frame(width: 400)
        .fixedSize(horizontal: false, vertical: true)
        #endif
    }

    private var hint: String {
        #if os(macOS)
        return "Drag to move it. Use the slider to zoom."
        #else
        return "Drag to move it. Pinch or use the slider to zoom."
        #endif
    }

    private var photo: some View {
        let shown = shown
        let x = (0.5 - CGFloat(crop.centerX)) * shown.width
        let y = (0.5 - CGFloat(crop.centerY)) * shown.height
        return Image(decorative: source, scale: 1)
            .resizable()
            .frame(width: shown.width, height: shown.height)
            .offset(x: x, y: y)
            .frame(width: canvas, height: canvas)
            .background(Color.gray.opacity(0.2))
            .overlay {
                CircleWindow(diameter: circle)
                    .fill(Color.black.opacity(0.55), style: FillStyle(eoFill: true))
            }
            .overlay {
                Circle().strokeBorder(Color.white.opacity(0.9), lineWidth: 1.5).frame(width: circle, height: circle)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .contentShape(Rectangle())
            .gesture(move)
            .simultaneousGesture(pinch)
            .accessibilityHidden(true)
    }

    private var zoomSlider: some View {
        HStack(spacing: 12) {
            Image(systemName: "minus.magnifyingglass").accessibilityHidden(true)
            Slider(value: zoom, in: PhotoCrop.zooms) { Text("Zoom") }
                .labelsHidden()
                .tint(Theme.teal)
            Image(systemName: "plus.magnifyingglass").accessibilityHidden(true)
        }
        .foregroundStyle(.secondary)
        .frame(width: canvas)
    }

    private var zoom: Binding<Double> {
        Binding { crop.zoom } set: { setZoom($0) }
    }

    private var move: some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                let start = dragStart ?? crop
                dragStart = start
                let shown = shown
                var next = crop
                next.centerX = start.centerX - Double(value.translation.width / shown.width)
                next.centerY = start.centerY - Double(value.translation.height / shown.height)
                crop = next.fitted(to: size)
            }
            .onEnded { _ in dragStart = nil }
    }

    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let start = zoomStart ?? crop.zoom
                zoomStart = start
                setZoom(start * Double(value.magnification))
            }
            .onEnded { _ in zoomStart = nil }
    }

    private func setZoom(_ zoom: Double) {
        var next = crop
        next.zoom = zoom
        crop = next.fitted(to: size)
    }

    private func save() {
        if let picture = ProfilePhoto.place(source, crop) { use(picture) }
        dismiss()
    }
}

/// Everything around a centered circle.
private struct CircleWindow: Shape {
    let diameter: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addEllipse(in: CGRect(x: rect.midX - diameter / 2, y: rect.midY - diameter / 2,
                                   width: diameter, height: diameter))
        return path
    }
}
