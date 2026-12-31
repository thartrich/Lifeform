#if DEBUG
import Observation
import SwiftData
import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Lifeform filled with three months of a made-up life, to see every screen at
/// work. It's only in builds run from Xcode, and always off when the app opens.
///
/// The person's own pages stay closed while it's on. It has a log, joint pages
/// and choices of its own, which are thrown away when it's switched off.
@MainActor
@Observable
final class FullView {
    static let shared = FullView()

    private(set) var isOn = false
    /// The moment between the two, with nothing on screen.
    private(set) var isChanging = false
    /// True from the first tap, so a second one can't begin another change.
    @ObservationIgnored private var isBusy = false
    @ObservationIgnored private var since = Date()
    /// Kept until the app quits, since a closing screen may still hold a page.
    @ObservationIgnored private var lives: [FullLife] = []

    private init() {}

    /// False when something is still open that could hold unsaved words, or
    /// if the made-up life couldn't be made. Then nothing changes.
    @discardableResult
    func turnOn() async -> Bool {
        guard !isOn, !isBusy, !hasSomethingOpen, Together.shared.sitting == nil, let life = FullLife() else { return false }
        isBusy = true
        defer { isBusy = false }
        await close()
        // Any notifications being planned finish with the person's own words.
        await Reminders.shared.settle()
        try? Keeping.ownContainer?.mainContext.save()
        Keeping.show(life)
        life.fill()
        lives.append(life)
        since = Date()
        isOn = true
        isChanging = false
        return true
    }

    func turnOff() async {
        guard isOn, !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        await close()
        Keeping.show(nil)
        isOn = false
        isChanging = false
        await Reminders.shared.reschedule()
    }

    /// Each new day begins with the person's own pages.
    func endIfNewDay() async {
        guard isOn, !Calendar.current.isDateInToday(since), Together.shared.sitting == nil else { return }
        await turnOff()
    }

    /// Takes everything off the screen and waits for it to finish saving.
    private func close() async {
        #if os(macOS)
        for window in NSApp.windows {
            window.makeFirstResponder(nil)
            if isOn { window.sheets.forEach { window.endSheet($0) } }
        }
        #else
        for window in Self.windows {
            window.endEditing(true)
            if isOn { window.rootViewController?.dismiss(animated: false) }
        }
        #endif
        // A field that was just left saves its words first.
        try? await Task.sleep(for: .seconds(0.1))
        isChanging = true
        try? await Task.sleep(for: .seconds(0.4))
    }

    #if os(macOS)
    private var hasSomethingOpen: Bool { NSApp.windows.contains { !$0.sheets.isEmpty } }
    #else
    private static var windows: [UIWindow] {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
    }
    private var hasSomethingOpen: Bool { Self.windows.contains { $0.rootViewController?.presentedViewController != nil } }
    #endif
}

/// On every screen while the full view is on.
struct FullViewSign: View {
    var body: some View {
        HStack(spacing: 12) {
            Text("Full view. A made-up life, not yours")
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            Button("Turn off") { Task { await FullView.shared.turnOff() } }
                .buttonStyle(.borderless)
                .foregroundStyle(Theme.tealLabel)
        }
        .font(.lfCallout)
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
    }
}
#endif
