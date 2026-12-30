import SwiftUI
#if os(iOS)
import UIKit
#else
import AppKit
import QuartzCore
#endif

/// Dissolves the whole app from one look to another: every open window at
/// once, title bars and system controls included. Everything stays usable
/// while it runs, and a new choice takes over right away.
@MainActor
enum Dissolve {
    static let seconds: Double = 2

    #if os(iOS)
    /// The old look still fading over each window.
    private static var fading: [ObjectIdentifier: UIView] = [:]

    /// Lays a picture of how things look now over each window, makes the
    /// change underneath, then fades the picture away.
    static func to(_ change: () -> Void) {
        var pictures: [(UIWindow, UIView)] = []
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows where !window.isHidden {
                // This includes a dissolve already on its way, so changing your
                // mind carries on from what's on screen.
                guard let picture = window.snapshotView(afterScreenUpdates: false) else { continue }
                picture.isUserInteractionEnabled = false
                picture.isAccessibilityElement = false
                picture.frame = window.bounds
                window.addSubview(picture)
                fading[ObjectIdentifier(window)]?.removeFromSuperview()
                fading[ObjectIdentifier(window)] = picture
                pictures.append((window, picture))
            }
        }
        change()
        for (window, picture) in pictures {
            UIView.animate(withDuration: seconds, delay: 0, options: [.curveEaseInOut, .allowUserInteraction]) {
                picture.alpha = 0
            } completion: { _ in
                picture.removeFromSuperview()
                if fading[ObjectIdentifier(window)] === picture { fading[ObjectIdentifier(window)] = nil }
            }
        }
    }
    #else
    /// Core Animation holds each window's old look, title bar and all, and
    /// dissolves it into whatever the window becomes. A new choice partway
    /// through replaces the dissolve with its own.
    static func to(_ change: () -> Void) {
        for window in NSApp.windows where window.isVisible {
            guard let content = window.contentView, let layer = (content.superview ?? content).layer else { continue }
            let transition = CATransition()
            transition.type = .fade
            transition.duration = seconds
            transition.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            layer.add(transition, forKey: "dissolve")
        }
        change()
    }
    #endif
}
