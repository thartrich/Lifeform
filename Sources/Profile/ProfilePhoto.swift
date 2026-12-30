import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
#if os(macOS)
import Security
#endif

/// The photo in the circle, and the whole one it was placed from.
struct ProfilePicture {
    let image: CGImage
    /// nil until it's needed. The store reads it from this device.
    var source: CGImage?
    var crop = PhotoCrop()
}

/// Which part of a photo sits in the circle. The center is a share of the
/// photo's width and height, so it means the same at any size.
struct PhotoCrop: Codable, Equatable {
    static let zooms: ClosedRange<Double> = 1...5

    var centerX = 0.5
    var centerY = 0.5
    /// At 1 the circle spans the photo's shorter side.
    var zoom = 1.0

    /// The width of the circle, in the photo's own pixels.
    func side(in size: CGSize) -> CGFloat { min(size.width, size.height) / CGFloat(zoom) }

    func rect(in size: CGSize) -> CGRect {
        let side = side(in: size)
        let x = size.width * CGFloat(centerX) - side / 2
        let y = size.height * CGFloat(centerY) - side / 2
        return CGRect(x: x, y: y, width: side, height: side)
    }

    /// The nearest place where the photo still fills the whole circle.
    func fitted(to size: CGSize) -> PhotoCrop {
        guard size.width > 0, size.height > 0 else { return PhotoCrop() }
        var fitted = self
        fitted.zoom = min(max(zoom, Self.zooms.lowerBound), Self.zooms.upperBound)
        let half = fitted.side(in: size) / 2
        let marginX = Double(half / size.width)
        let marginY = Double(half / size.height)
        fitted.centerX = min(max(centerX, marginX), 1 - marginX)
        fitted.centerY = min(max(centerY, marginY), 1 - marginY)
        return fitted
    }
}

/// Opens, crops and saves photos. What's kept is only the picture: where and
/// when it was taken is left behind.
enum ProfilePhoto {
    static let circleSide = 640
    static let sourceSide = 2048

    /// A copy no larger than `side`, the right way up, on white where it was
    /// see-through.
    static func open(_ data: Data, side: Int = sourceSide) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: side,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return draw(image, width: image.width, height: image.height)
    }

    /// A file someone chose or dropped.
    static func open(_ url: URL) -> CGImage? {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return nil }
        return open(data)
    }

    static func place(_ source: CGImage, _ crop: PhotoCrop) -> ProfilePicture? {
        let size = CGSize(width: source.width, height: source.height)
        let fitted = crop.fitted(to: size)
        guard let part = source.cropping(to: fitted.rect(in: size)),
              let image = draw(part, width: circleSide, height: circleSide) else { return nil }
        return ProfilePicture(image: image, source: source, crop: fitted)
    }

    static func jpeg(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }

    private static func draw(_ image: CGImage, width: Int, height: Int) -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        let area = CGRect(x: 0, y: 0, width: width, height: height)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(area)
        context.interpolationQuality = .high
        context.draw(image, in: area)
        return context.makeImage()
    }
}

#if os(macOS)
/// Whether this build may open files the person chooses. It's set in Xcode
/// under Signing & Capabilities, App Sandbox, User Selected File.
enum FilePermission {
    static let isGranted: Bool = {
        guard let task = SecTaskCreateFromSelf(nil) else { return false }
        func has(_ name: String) -> Bool {
            let value = SecTaskCopyValueForEntitlement(task, "com.apple.security.\(name)" as CFString, nil)
            return (value as? Bool) ?? false
        }
        guard has("app-sandbox") else { return true }
        return has("files.user-selected.read-only") || has("files.user-selected.read-write")
    }()
}
#endif
