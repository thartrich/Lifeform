import Foundation
import LocalAuthentication
import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Face ID, Touch ID, or the device's own passcode or password. Lifeform keeps
/// no passcode of its own and never sees this one.
@MainActor
enum DeviceLock {
    /// False on a device with no passcode, which can't be locked this way.
    static var isSet: Bool {
        var error: NSError?
        return LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) || !isMissing(error)
    }

    /// True once the owner has shown it's them. Anything unexpected stays locked.
    static func open() async -> Bool {
        // A new one each time, so an earlier success is never reused.
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return isMissing(error) }
        #if os(macOS)
        let reason = "open the rest of your Lifeform"
        #else
        let reason = "Open the rest of your Lifeform"
        #endif
        return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }

    private static func isMissing(_ error: NSError?) -> Bool {
        error?.domain == LAError.errorDomain && error?.code == LAError.Code.passcodeNotSet.rawValue
    }

    /// Puts away anything still open on top of a window. What's behind it has
    /// already been replaced.
    static func clearScreen() {
        #if os(macOS)
        for window in NSApp.windows {
            for sheet in window.sheets { window.endSheet(sheet) }
            if window.identifier?.rawValue.contains("Settings") == true { window.close() }
        }
        #else
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows { window.rootViewController?.dismiss(animated: false) }
        }
        #endif
    }
}

/// Around everything Lifeform shows in a window. During a sitting nothing
/// private is there at all, not even hidden behind the turn.
struct SittingGate<Content: View>: View {
    /// What this window shows during a sitting: the turn, or a closed door.
    var showsTurn = true
    @ViewBuilder let content: () -> Content

    var body: some View {
        if Together.shared.sitting == nil {
            content()
        } else if showsTurn {
            SittingView()
        } else {
            VStack(spacing: 12) {
                Image(systemName: "lock").font(.lfTitle).foregroundStyle(Theme.tealLabel).accessibilityHidden(true)
                Text("Closed while someone has a turn").font(.lfTitle3)
            }
            .padding(40)
            .frame(maxWidth: .infinity, minHeight: 240)
            .background(Paper())
        }
    }
}

/// Said before the device changes hands, wherever that could happen.
struct NoPasscodeNote: View {
    var body: some View {
        if !DeviceLock.isSet {
            Label("This device has no passcode, so Lifeform can't lock the rest while someone else has it. You can set one in system settings.",
                  systemImage: "lock.open")
                .font(.lfCallout)
                .lineSpacing(3)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .modifier(SoftFill())
        }
    }
}
