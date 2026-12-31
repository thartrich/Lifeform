import CoreGraphics
import Foundation
import Observation

/// Who the person is, in their own words. There's no account and no sign-in:
/// it's kept with the app on this device. It holds only what bears on living
/// their life, so there's no email, birthday, job title or location.
@Observable
final class ProfileStore {
    static var shared: ProfileStore { Keeping.pick(own) { ProfileStore(in: Keeping.defaults) } }
    private static let own = ProfileStore(in: .standard)

    private static let nameKey = "profileName"
    private static let aboutKey = "profileAbout"
    private static let fullLifeKey = "profileFullLife"
    private static let cropKey = "profilePhotoCrop"

    private(set) var name: String
    private(set) var about: String
    private(set) var fullLife: String
    private(set) var photo: ProfilePicture?

    var isEmpty: Bool { name.isEmpty && about.isEmpty && fullLife.isEmpty && photo == nil }

    private let defaults: UserDefaults

    private init(in defaults: UserDefaults) {
        self.defaults = defaults
        name = defaults.string(forKey: Self.nameKey) ?? ""
        about = defaults.string(forKey: Self.aboutKey) ?? ""
        fullLife = defaults.string(forKey: Self.fullLifeKey) ?? ""
        if let image = Self.read(photoURL, side: ProfilePhoto.circleSide) {
            let crop = defaults.data(forKey: Self.cropKey).flatMap { try? JSONDecoder().decode(PhotoCrop.self, from: $0) }
            photo = ProfilePicture(image: image, crop: crop ?? PhotoCrop())
        }
    }

    func save(_ draft: ProfileDraft) {
        name = draft.name.trimmed
        about = draft.about.trimmed
        fullLife = draft.fullLife.trimmed
        defaults.set(name, forKey: Self.nameKey)
        defaults.set(about, forKey: Self.aboutKey)
        defaults.set(fullLife, forKey: Self.fullLifeKey)
        if photo?.image !== draft.photo?.image {
            photo = draft.photo
            writePhoto()
        }
    }

    /// Clears the name, the photo and both answers. Values, principles, areas
    /// and seasons live elsewhere and stay.
    func remove() { save(ProfileDraft()) }

    /// The whole photo behind the circle, to place it again.
    func loadSource() -> CGImage? { Self.read(sourceURL, side: ProfilePhoto.sourceSide) }

    private var folder: URL { Keeping.photos(for: defaults) }
    private var photoURL: URL { folder.appending(path: "photo.jpg") }
    private var sourceURL: URL { folder.appending(path: "original.jpg") }

    private static func read(_ url: URL, side: Int) -> CGImage? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return ProfilePhoto.open(data, side: side)
    }

    private func writePhoto() {
        write(photo?.image, to: photoURL)
        write(photo?.source, to: sourceURL)
        let crop = photo.flatMap { try? JSONEncoder().encode($0.crop) }
        defaults.set(crop, forKey: Self.cropKey)
    }

    private func write(_ image: CGImage?, to url: URL) {
        guard let image, let data = ProfilePhoto.jpeg(image) else {
            try? FileManager.default.removeItem(at: url)
            return
        }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}

/// A profile being written, before it's saved.
struct ProfileDraft {
    var name = ""
    var about = ""
    var fullLife = ""
    var photo: ProfilePicture?

    init() {}

    init(_ store: ProfileStore) {
        name = store.name
        about = store.about
        fullLife = store.fullLife
        photo = store.photo
    }
}
