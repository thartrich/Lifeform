import Foundation
import SwiftData
import SwiftUI

/// Where everything is kept: the log, the joint pages and the small choices.
/// Every store and screen asks here, so the full view can put a made-up life
/// in front without touching the person's own. In a released copy there's only
/// the person's own.
enum Keeping {
    /// The person's own log. Set once, as the app opens.
    static var ownContainer: ModelContainer?

    #if DEBUG
    /// The made-up life that's showing, if one is.
    private(set) static var full: FullLife?

    static func show(_ life: FullLife?) { full = life }

    static var isFullView: Bool { full != nil }
    static var container: ModelContainer? { full?.container ?? ownContainer }
    static var joint: ModelContainer? { full?.joint }
    static var defaults: UserDefaults { full?.defaults ?? .standard }

    /// The person's own store, or the made-up one while it's showing. The own
    /// one always reads and writes the same place, whatever is showing.
    static func pick<Store: AnyObject>(_ own: @autoclosure () -> Store, full make: () -> Store) -> Store {
        guard let full else { return own() }
        let key = ObjectIdentifier(Store.self)
        if let made = full.stores[key] as? Store { return made }
        let made = make()
        full.stores[key] = made
        return made
    }
    #else
    static var isFullView: Bool { false }
    static var container: ModelContainer? { ownContainer }
    static var joint: ModelContainer? { nil }
    static var defaults: UserDefaults { .standard }

    static func pick<Store: AnyObject>(_ own: @autoclosure () -> Store, full make: () -> Store) -> Store { own() }
    #endif

    /// The folder for a profile photo.
    static func photos(for defaults: UserDefaults) -> URL {
        #if DEBUG
        if defaults !== UserDefaults.standard { return FullLife.photos }
        #endif
        return URL.applicationSupportDirectory.appending(path: "Profile")
    }
}

/// Around each window, so everything in it reads and writes one life.
struct LifeGate<Content: View>: View {
    /// Keeps a window's height for the moment it's empty.
    var blankHeight: CGFloat = 0
    @ViewBuilder let content: () -> Content

    var body: some View {
        #if DEBUG
        let view = FullView.shared
        Group {
            if view.isChanging {
                // Everything closes first, so nothing on screen can carry over.
                Paper().frame(maxWidth: .infinity, minHeight: blankHeight, maxHeight: .infinity)
            } else {
                content()
            }
        }
        .id(view.isOn)
        .kept()
        #else
        content().kept()
        #endif
    }
}

private extension View {
    @ViewBuilder
    func kept() -> some View {
        if let container = Keeping.container {
            modelContainer(container).defaultAppStorage(Keeping.defaults)
        }
    }
}

extension View {
    /// Says so for as long as the full view is on.
    @ViewBuilder
    func fullViewSign() -> some View {
        #if DEBUG
        if Keeping.isFullView {
            #if os(iOS)
            tabViewBottomAccessory { FullViewSign() }
            #else
            safeAreaInset(edge: .bottom) {
                FullViewSign()
                    .frame(maxWidth: 420)
                    .glassEffect(.regular, in: Capsule())
                    .padding(12)
            }
            #endif
        } else {
            self
        }
        #else
        self
        #endif
    }
}
