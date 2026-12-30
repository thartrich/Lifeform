import CoreGraphics
import Foundation
import ImageIO
import Observation
import UniformTypeIdentifiers

/// Who the person is, in their own words. There's no account and no sign-in:
/// it's kept with the app on this device. It holds only what bears on living
/// their life, so there's no email, birthday, job title or location.
@Observable
final class ProfileStore {
    static let shared = ProfileStore()

    private static let nameKey = "profileName"
    private static let aboutKey = "profileAbout"
    private static let fullLifeKey = "profileFullLife"

    private(set) var name: String
    private(set) var about: String
    private(set) var fullLife: String
    private(set) var photo: CGImage?

    var isEmpty: Bool { name.isEmpty && about.isEmpty && fullLife.isEmpty && photo == nil }

    private init() {
        let defaults = UserDefaults.standard
        name = defaults.string(forKey: Self.nameKey) ?? ""
        about = defaults.string(forKey: Self.aboutKey) ?? ""
        fullLife = defaults.string(forKey: Self.fullLifeKey) ?? ""
        photo = (try? Data(contentsOf: Self.photoURL)).flatMap(ProfilePhoto.shrink)
    }

    func save(_ draft: ProfileDraft) {
        name = draft.name.trimmed
        about = draft.about.trimmed
        fullLife = draft.fullLife.trimmed
        let defaults = UserDefaults.standard
        defaults.set(name, forKey: Self.nameKey)
        defaults.set(about, forKey: Self.aboutKey)
        defaults.set(fullLife, forKey: Self.fullLifeKey)
        if photo !== draft.photo {
            photo = draft.photo
            writePhoto()
        }
    }

    /// Clears the name, the photo and both answers. Values, principles, areas
    /// and seasons live elsewhere and stay.
    func remove() { save(ProfileDraft()) }

    private static var photoURL: URL {
        URL.applicationSupportDirectory.appending(path: "Profile/photo.jpg")
    }

    private func writePhoto() {
        let url = Self.photoURL
        guard let photo, let data = ProfilePhoto.jpeg(photo) else {
            try? FileManager.default.removeItem(at: url)
            return
        }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}

/// A profile being written, before it's saved.
struct ProfileDraft {
    var name = ""
    var about = ""
    var fullLife = ""
    var photo: CGImage?

    init() {}

    init(_ store: ProfileStore) {
        name = store.name
        about = store.about
        fullLife = store.fullLife
        photo = store.photo
    }
}

/// Makes a small copy of a chosen photo. The copy is only the picture: where
/// and when it was taken is left behind.
enum ProfilePhoto {
    static func shrink(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 640,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    static func jpeg(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}
