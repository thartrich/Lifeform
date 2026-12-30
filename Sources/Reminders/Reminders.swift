import Foundation
import Observation
import UserNotifications
#if os(macOS)
import AppKit
import ServiceManagement
#endif

enum SettingsKey {
    static let appearance = "appearance"
    static let style = "style"
    static let onboarded = "onboarded"
    static let values = "values"
    static let rhythm = "rhythm"
    static let reachOut = "reachOut"
    static let setWeekday = "setWeekday"
    static let lookBackWeekday = "lookBackWeekday"
    static let principlesPerDay = "principlesPerDay"
    static let scheduledReminderOn = "scheduledReminderOn"
    static let reminderHour = "reminderHour"
    static let reminderMinute = "reminderMinute"
    static let lookBackReminderOn = "lookBackReminderOn"
    static let lookBackHour = "lookBackHour"
    static let lookBackMinute = "lookBackMinute"
    static let nudgeOnUnlock = "nudgeOnUnlock"
    static let unlockOpensPractice = "unlockOpensPractice"
    static let limitToMorning = "limitToMorning"
    static let morningStartHour = "morningStartHour"
    static let morningEndHour = "morningEndHour"
    static let lastSetAt = "lastSetAt"
    static let lastNudgeAt = "lastNudgeAt"
    static let openIntention = "openIntention"
}

extension Notification.Name {
    /// Asks the Mac app to bring its main window forward.
    static let openMainWindow = Notification.Name("Lifeform.openMainWindow")
}

/// The full-screen moments of the app. One shows at a time.
enum AppSheet: String, Identifiable {
    case welcome, practice, close
    /// The welcome again, opened from Settings.
    case intro, setup, tryAsNew
    var id: String { rawValue }
}

/// Shared app state that notification taps and Mac wake events can reach.
@MainActor
@Observable
final class AppState {
    static let shared = AppState()
    var sheet: AppSheet?
}

/// Local notifications, sent only when the person has asked Lifeform to reach
/// out. No server is involved.
@MainActor
final class Reminders: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Reminders()

    private let center = UNUserNotificationCenter.current()
    private let defaults = UserDefaults.standard
    private let setPrefix = "morning-"
    private let closePrefix = "close-"

    static func registerDefaults() {
        #if os(macOS)
        let scheduled = false   // On the Mac, unlocking is the main reminder.
        #else
        let scheduled = true
        #endif
        UserDefaults.standard.register(defaults: [
            SettingsKey.reachOut: false,
            SettingsKey.setWeekday: 2,        // Monday
            SettingsKey.lookBackWeekday: 1,   // Sunday
            SettingsKey.principlesPerDay: 3,
            SettingsKey.scheduledReminderOn: scheduled,
            SettingsKey.reminderHour: 7,
            SettingsKey.reminderMinute: 30,
            SettingsKey.lookBackReminderOn: true,
            SettingsKey.lookBackHour: 21,
            SettingsKey.lookBackMinute: 0,
            SettingsKey.nudgeOnUnlock: true,
            SettingsKey.unlockOpensPractice: true,
            SettingsKey.limitToMorning: false,
            SettingsKey.morningStartHour: 5,
            SettingsKey.morningEndHour: 12,
        ])
    }

    func configure() {
        Self.registerDefaults()
        center.delegate = self
    }

    private var reachesOut: Bool {
        defaults.bool(forKey: SettingsKey.reachOut) && Rhythm.saved != .own
    }

    /// Call when the person changes whether Lifeform reaches out. Permission is
    /// asked for only once they've said yes.
    func reachOutChanged() async {
        if reachesOut {
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
        }
        #if os(macOS)
        // Noticing the first unlock only works while the app is running.
        if reachesOut {
            try? SMAppService.mainApp.register()
        } else {
            try? await SMAppService.mainApp.unregister()
        }
        #endif
        await reschedule()
    }

    // MARK: Where the current day, week or month stands

    /// Whether an intention is already set for the current day, week or month.
    var isSet: Bool {
        guard let last = defaults.object(forKey: SettingsKey.lastSetAt) as? Date,
              let interval = Rhythm.saved.interval(containing: Date()) else { return false }
        return interval.holds(last)
    }

    func markSet(intention: String) {
        defaults.set(Date(), forKey: SettingsKey.lastSetAt)
        defaults.set(intention, forKey: SettingsKey.openIntention)
        center.removeAllDeliveredNotifications()
        Task { await reschedule() }
    }

    func markClosed() {
        defaults.removeObject(forKey: SettingsKey.openIntention)
        center.removeAllDeliveredNotifications()
        Task { await reschedule() }
    }

    // MARK: Scheduled reminders

    /// Schedules a short run of reminders. If the app isn't opened for a while
    /// they run out by themselves, so someone who has gone quiet isn't chased.
    func reschedule() async {
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        center.removePendingNotificationRequests(
            withIdentifiers: pending.filter { $0.hasPrefix(setPrefix) || $0.hasPrefix(closePrefix) })

        guard reachesOut else { return }
        if defaults.bool(forKey: SettingsKey.scheduledReminderOn) { await scheduleSetting() }
        if defaults.bool(forKey: SettingsKey.lookBackReminderOn) { await scheduleLookBack() }
    }

    private func scheduleSetting() async {
        let rhythm = Rhythm.saved
        let runs = switch rhythm {
        case .daily: 7
        case .weekly: 3
        case .monthly: 2
        case .own: 0
        }
        var date = Date()
        for run in 0..<runs {
            guard let interval = rhythm.interval(containing: date) else { return }
            date = interval.end
            if run == 0 && isSet { continue }
            await schedule(id: setPrefix + Self.dayKey(interval.start), on: interval.start,
                           hour: SettingsKey.reminderHour, minute: SettingsKey.reminderMinute,
                           content: Self.settingContent(for: interval.start))
        }
    }

    /// Only for an intention that's been set, and in the person's own words.
    private func scheduleLookBack() async {
        guard isSet, let intention = defaults.string(forKey: SettingsKey.openIntention),
              let interval = Rhythm.saved.interval(containing: Date()) else { return }
        let calendar = Calendar.current
        var day = interval.start
        switch Rhythm.saved {
        case .weekly:
            let weekday = defaults.integer(forKey: SettingsKey.lookBackWeekday)
            day = (0..<7)
                .compactMap { calendar.date(byAdding: .day, value: $0, to: interval.start) }
                .first { calendar.component(.weekday, from: $0) == weekday } ?? interval.start
        case .monthly:
            day = calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.start
        case .daily, .own:
            break
        }
        let content = UNMutableNotificationContent()
        content.title = Rhythm.saved.closeTitle
        content.body = intention.isEmpty ? "How did it go?" : "“\(intention)” Did you carry it?"
        content.sound = .default
        await schedule(id: closePrefix + Self.dayKey(day), on: day,
                       hour: SettingsKey.lookBackHour, minute: SettingsKey.lookBackMinute, content: content)
    }

    private func schedule(id: String, on day: Date, hour: String, minute: String,
                          content: UNMutableNotificationContent) async {
        let calendar = Calendar.current
        guard let fireDate = calendar.date(bySettingHour: defaults.integer(forKey: hour),
                                           minute: defaults.integer(forKey: minute), second: 0, of: day),
              fireDate > Date() else { return }
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    private static func dayKey(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    private static func settingContent(for date: Date) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "Arrive whole."
        let lines = PrincipleStore.shared.all.map(\.line).filter { !$0.isEmpty }
        content.body = lines.isEmpty
            ? "Your practice is here when you are."
            : lines[Principles.dayNumber(for: date) % lines.count]
        content.sound = .default
        return content
    }

    // MARK: Mac unlock

    /// Called when the Mac is unlocked, wakes, or logs in. Acts once per day,
    /// week or month, if the person asked to be reached and hasn't set an
    /// intention yet.
    func startOfDayDetected() async {
        guard reachesOut, defaults.bool(forKey: SettingsKey.nudgeOnUnlock), !isSet,
              let interval = Rhythm.saved.interval(containing: Date()) else { return }
        if let last = defaults.object(forKey: SettingsKey.lastNudgeAt) as? Date, interval.holds(last) { return }
        if defaults.bool(forKey: SettingsKey.limitToMorning) {
            let hour = Calendar.current.component(.hour, from: Date())
            let start = defaults.integer(forKey: SettingsKey.morningStartHour)
            let end = defaults.integer(forKey: SettingsKey.morningEndHour)
            guard hour >= start && hour < end else { return }
        }

        defaults.set(Date(), forKey: SettingsKey.lastNudgeAt)

        if defaults.bool(forKey: SettingsKey.unlockOpensPractice) {
            open(.practice)
        } else {
            let request = UNNotificationRequest(identifier: "unlock-" + Self.dayKey(Date()),
                                                content: Self.settingContent(for: Date()),
                                                trigger: nil)
            try? await center.add(request)
        }
    }

    func open(_ sheet: AppSheet) {
        // Never swap away something the person is in the middle of writing.
        if AppState.shared.sheet == nil { AppState.shared.sheet = sheet }
        #if os(macOS)
        NotificationCenter.default.post(name: .openMainWindow, object: nil)
        NSApp.activate()
        #endif
    }

    // MARK: UNUserNotificationCenterDelegate

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        let isLookBack = response.notification.request.identifier.hasPrefix("close-")
        await MainActor.run { Reminders.shared.open(isLookBack ? .close : .practice) }
    }
}
