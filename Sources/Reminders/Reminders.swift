import Foundation
import Observation
import SwiftData
import UserNotifications
#if os(macOS)
import AppKit
import ServiceManagement
#else
import UIKit
#endif

enum SettingsKey {
    static let appearance = "appearance"
    static let style = "style"
    static let onboarded = "onboarded"
    static let values = "values"
    static let rhythm = "rhythm"
    /// What earlier versions kept, read once to start the frequency from.
    static let reachOut = "reachOut"
    static let setWeekday = "setWeekday"
    static let lookBackWeekday = "lookBackWeekday"
    static let principlesPerDay = "principlesPerDay"
    static let reminderHour = "reminderHour"
    static let reminderMinute = "reminderMinute"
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
    /// When each page's step was last planned for a notification.
    static let toldPages = "toldPages"
}

extension Notification.Name {
    /// Asks the Mac app to bring its main window forward.
    static let openMainWindow = Notification.Name("Lifeform.openMainWindow")
}

/// The places in the app: tabs on iPhone, rows of the sidebar on Mac and iPad.
/// Log and Insights share one, with a switch between them.
enum AppSection: String, CaseIterable, Identifiable {
    case today, life, log, insights

    var id: Self { self }
    var title: String {
        switch self {
        case .today: "Today"
        case .life: "My designed life"
        case .log: "Look back"
        case .insights: "Insights"
        }
    }

    var symbol: String {
        switch self {
        case .today: "sunrise"
        case .log: "book.closed"
        case .insights: "sparkles"
        case .life: "circle.grid.cross"
        }
    }
}

/// The full-screen moments of the app. One shows at a time.
enum AppSheet: String, Identifiable {
    case welcome, practice, close
    /// The welcome again, opened from Settings.
    case intro, setup, tryAsNew
    /// Three months of an invented person.
    case tour
    /// The guided month: its opening, the whole of it, and its last page.
    case monthOpening, month, monthEnd
    var id: String { rawValue }
}

/// Shared app state that notification taps and Mac wake events can reach.
@MainActor
@Observable
final class AppState {
    static var shared: AppState { Keeping.pick(own) { AppState() } }
    private static let own = AppState()
    var sheet: AppSheet?
    var section: AppSection = .today {
        didSet { if section == .log || section == .insights { lookBack = section } }
    }
    /// Whichever of Log and Insights was showing last.
    private(set) var lookBack: AppSection = .log
    /// The part of life that was chosen. nil is the whole life.
    private(set) var lifeArea: String?
    /// The part of life that's showing. With only one, Life opens on it.
    var shownPart: String? {
        let parts = AreaStore.shared.all
        return parts.count == 1 ? parts.first : lifeArea.flatMap { parts.contains($0) ? $0 : nil }
    }
    /// What's open on top of it.
    var lifePath: [LifeStop] = []
    /// An iPad's tab bar is open as a sidebar, which lists the parts itself.
    var hasSidebar = false
    /// The area Log is showing. nil shows every entry.
    var logArea: String?
    /// Log shows only milestones.
    var logMilestones = false

    /// Goes to an area's page, or to the whole life. One that's set aside
    /// opens on top, since it has no place of its own.
    func openLife(_ area: String?) {
        let store = AreaStore.shared
        let isAside = area.map(store.aside.contains) ?? false
        lifeArea = isAside ? nil : area
        lifePath = isAside ? [.area(area ?? "")] : []
        section = .life
    }

    /// Goes to the season, which sits at the top of the whole life.
    func openSeason() {
        openLife(nil)
        lifePath.append(.season(nil))
    }

    /// The page Today is asking about, held here so it's still there after a
    /// look at another part of the app.
    var asking: PersistentIdentifier?

    /// Goes to the page of something they keep going with.
    func openPage(_ note: Note) {
        openLife(note.areas.first)
        lifePath.append(.log(.note(note)))
    }

    /// Goes to a milestone, with the page it came from behind it.
    func openMilestone(_ note: Note, from page: Note? = nil) {
        openLife((page ?? note).areas.first)
        if let page { lifePath.append(.log(.note(page))) }
        lifePath.append(.log(.note(note)))
    }

    func openPage(key: String) {
        let notes = (try? Keeping.container?.mainContext.fetch(FetchDescriptor<Note>())) ?? []
        if let note = notes.first(where: { $0.key == key }) { openPage(note) }
    }

    func openJoint(_ page: JointPage) {
        openLife(Together.shared.areas(of: page).first)
        lifePath.append(.joint(page.key))
    }

    func openLog(_ area: String?, milestones: Bool = false) {
        logArea = area
        logMilestones = milestones
        section = .log
    }
}

/// Local notifications, as often as the person chose and never by default. All
/// of them are planned on this device, with no server involved.
@MainActor
final class Reminders: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Reminders()

    private let center = UNUserNotificationCenter.current()
    private var defaults: UserDefaults { Keeping.defaults }
    private var planning: Task<Void, Never>?

    /// The person's log, to quote their commitment and their reason.
    private var container: ModelContainer? { Keeping.container }

    static func registerDefaults() {
        let reachedOut = UserDefaults.standard.bool(forKey: SettingsKey.reachOut)
        UserDefaults.standard.register(defaults: [
            SettingsKey.frequency: (reachedOut ? Frequency.rhythm : .never).rawValue,
            SettingsKey.notifyWeekday: 2,     // Monday
            SettingsKey.showsWords: true,
            SettingsKey.setWeekday: 2,        // Monday
            SettingsKey.lookBackWeekday: 1,   // Sunday
            SettingsKey.principlesPerDay: 3,
            SettingsKey.reminderHour: 7,
            SettingsKey.reminderMinute: 30,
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
        // The three are counted from now for anyone updating.
        if defaults.object(forKey: SettingsKey.lastHereAt) == nil { defaults.set(Date(), forKey: SettingsKey.lastHereAt) }
    }

    /// Call when the person changes how often they're notified. Permission is
    /// asked for only once they've said yes.
    func frequencyChanged() async {
        guard !Keeping.isFullView else { return }
        let frequency = Frequency.saved
        if frequency != .never {
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
        }
        #if os(macOS)
        // Noticing the first unlock only works while the app is running.
        if frequency.isRegular {
            try? SMAppService.mainApp.register()
        } else {
            try? await SMAppService.mainApp.unregister()
        }
        #endif
        markHere()
    }

    /// Whether the system is holding back notifications the person asked for.
    func isBlocked() async -> Bool {
        guard !Keeping.isFullView, Frequency.saved != .never else { return false }
        return await center.notificationSettings().authorizationStatus == .denied
    }

    /// Where the system keeps Lifeform's notification permission.
    static var systemSettingsURL: URL? {
        #if os(macOS)
        return URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")
        #else
        return URL(string: UIApplication.openNotificationSettingsURLString)
        #endif
    }

    /// The person wrote something or changed these choices, so the count of
    /// unanswered notes and the quiet stretch both begin again.
    func markHere() {
        defaults.set(Date(), forKey: SettingsKey.lastHereAt)
        defaults.set(0, forKey: SettingsKey.nudgesSinceHere)
        Task { await reschedule() }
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
        clearDelivered()
        markHere()
    }

    func markClosed() {
        defaults.removeObject(forKey: SettingsKey.openIntention)
        clearDelivered()
        markHere()
    }

    /// The full view leaves what was really sent where it is.
    private func clearDelivered() {
        if !Keeping.isFullView { center.removeAllDeliveredNotifications() }
    }

    // MARK: Planning

    /// Waits until nothing is being planned.
    func settle() async {
        while let running = planning {
            await running.value
            if planning == running { planning = nil }
        }
    }

    /// Plans the next few notes. Runs one at a time, so two changes close
    /// together can't leave an old plan behind.
    func reschedule() async {
        let before = planning
        let task = Task {
            await before?.value
            await plan()
        }
        planning = task
        await task.value
    }

    /// While someone else has a turn, nothing private may arrive on screen.
    /// What was planned is taken back, and planned again afterwards.
    private var isHeld: Bool { Together.shared.sitting != nil }

    func hold() {
        guard !Keeping.isFullView else { return }
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
        // Again after any planning that's already on its way.
        Task { await reschedule() }
    }

    private func plan() async {
        // The full view plans nothing, so what's planned from the person's own
        // pages still arrives.
        guard !Keeping.isFullView else { return }
        guard !isHeld else {
            center.removeAllPendingNotificationRequests()
            center.removeAllDeliveredNotifications()
            return
        }
        let kinds: [ReminderPlan.Kind] = [.set, .carry, .close, .quiet]
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: pending.filter { id in
            id.hasPrefix(Self.pagePrefix) || id.hasPrefix(Self.monthPrefix) || kinds.contains { id.hasPrefix($0.rawValue + "-") }
        })
        let plan = currentPlan
        let regular = plan.regular
        let carried = carriedPages(in: regular)
        for (index, note) in (regular + [plan.quiet].compactMap { $0 }).enumerated() where note.date > Date() {
            guard !isHeld else { return }
            let page = carried[index]
            let when = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: note.date)
            let question = page == nil ? monthQuestion(for: note) : nil
            let prefix = page != nil ? Self.pagePrefix : (question != nil ? Self.monthPrefix : note.kind.rawValue + "-")
            let request = UNNotificationRequest(identifier: prefix + Self.dayKey(note.date),
                                                content: page.map { content(for: $0) } ?? question.map { content(asking: $0) } ?? content(for: note),
                                                trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false))
            try? await center.add(request)
        }
    }

    // MARK: Something to pick up

    private static let pagePrefix = "page-"
    private static let monthPrefix = "month-"

    /// In a guided month, the day's question takes the place of the usual
    /// words. It never adds a reminder. A growing habit keeps its turn.
    private func monthQuestion(for note: ReminderPlan.Note) -> String? {
        guard note.kind == .set || note.kind == .carry, defaults.bool(forKey: SettingsKey.showsWords),
              MonthStore.shared.month != nil, habitWords(on: note.date) == nil else { return nil }
        let notes = (try? container?.mainContext.fetch(FetchDescriptor<Note>())) ?? []
        return MonthStore.shared.question(on: note.date, in: notes)
    }

    private func content(asking question: String) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.sound = .default
        content.title = "Something to carry"
        content.body = question
        return content
    }

    /// Something with a day to be asked about, private or joint.
    private struct Waiting {
        let key: String
        let day: Date
        let step: String
        let question: String
        /// nil for a joint page, which waits on Today for everyone to be there.
        var note: Note?

        var id: String { "\(key) \(Int(day.timeIntervalSince1970))" }
    }

    /// Soonest first. A joint page lends only the step they chose together.
    private var waitingPages: [Waiting] {
        let all = (try? container?.mainContext.fetch(FetchDescriptor<Note>())) ?? []
        let mine = all.compactMap { note -> Waiting? in
            guard note.isUnderway, note.passes < 3, !note.key.isEmpty, let day = note.nextDay else { return nil }
            if note.isGrowing, let habit = note.habit, habit.askAt == day {
                return Waiting(key: note.key, day: day, step: habit.words, question: Habit.question, note: note)
            }
            return Waiting(key: note.key, day: day, step: note.step.trimmed, question: Ask.how.questions[0], note: note)
        }
        let joint = Together.shared.waitingSteps.map {
            Waiting(key: $0.page.key, day: $0.day, step: $0.step.trimmed, question: "Pick it up when you're together.")
        }
        return (mine + joint).filter { !Care.isNeeded(for: $0.step) }.sorted { $0.day < $1.day }
    }

    /// The page each planned note carries instead of its usual words, by its
    /// place in the plan.
    private func carriedPages(in notes: [ReminderPlan.Note]) -> [Int: Waiting] {
        let pages = waitingPages
        let told = defaults.dictionary(forKey: SettingsKey.toldPages) as? [String: Date] ?? [:]
        let plan = PagePlan.carry(pages.map { PagePlan.Page(id: $0.id, day: $0.day) },
                                  in: notes, told: told)
        // Only what's still waiting is remembered.
        var next = told.filter { entry in entry.value <= Date() && pages.contains { $0.id == entry.key } }
        for (index, page) in plan { next[page.id] = notes[index].date }
        defaults.set(next, forKey: SettingsKey.toldPages)
        return plan.compactMapValues { found in pages.first { $0.id == found.id } }
    }

    private func content(for page: Waiting) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.sound = .default
        if defaults.bool(forKey: SettingsKey.showsWords), !page.step.isEmpty {
            content.title = page.step
            content.body = page.question
        } else {
            content.title = "Lifeform"
            content.body = "Something of yours is ready to pick up."
        }
        return content
    }

    private var currentPlan: ReminderPlan {
        var plan = ReminderPlan(
            frequency: .saved, rhythm: .saved,
            since: defaults.object(forKey: SettingsKey.lastHereAt) as? Date ?? Date(),
            lastSetAt: defaults.object(forKey: SettingsKey.lastSetAt) as? Date,
            hasOpenIntention: defaults.string(forKey: SettingsKey.openIntention) != nil,
            hour: defaults.integer(forKey: SettingsKey.reminderHour),
            minute: defaults.integer(forKey: SettingsKey.reminderMinute),
            lookBackHour: defaults.integer(forKey: SettingsKey.lookBackHour),
            lookBackMinute: defaults.integer(forKey: SettingsKey.lookBackMinute),
            weekday: defaults.integer(forKey: SettingsKey.notifyWeekday),
            lookBackWeekday: defaults.integer(forKey: SettingsKey.lookBackWeekday))
        #if os(macOS)
        plan.skipsSetting = defaults.bool(forKey: SettingsKey.nudgeOnUnlock)
        #endif
        return plan
    }

    // MARK: Words

    /// The person's own words, or a plain line when they'd rather not have
    /// them on a locked screen.
    private func content(for note: ReminderPlan.Note) -> UNMutableNotificationContent {
        let showsWords = defaults.bool(forKey: SettingsKey.showsWords)
        let intention = showsWords ? defaults.string(forKey: SettingsKey.openIntention) ?? "" : ""
        let content = UNMutableNotificationContent()
        content.sound = .default
        switch note.kind {
        case .set:
            let lines = showsWords ? PrincipleStore.shared.all.map(\.line).filter { !$0.isEmpty } : []
            content.title = "Arrive whole."
            content.body = lines.isEmpty
                ? "Your practice is here when you are."
                : lines[Principles.dayNumber(for: note.date) % lines.count]
        case .carry:
            content.title = Rhythm.saved == .monthly ? "This month" : "This week"
            content.body = intention.isEmpty ? "A moment for what you set in motion." : "“\(intention)”"
        case .close:
            content.title = Rhythm.saved.closeTitle
            content.body = intention.isEmpty ? "A moment to look back." : "“\(intention)” Did you carry it?"
        case .quiet:
            let question = "Is it still the life you want?"
            let season = showsWords ? openSeason : nil
            if let season, !season.commitment.trimmed.isEmpty {
                content.title = season.commitment.trimmed
                content.body = season.motive.trimmed.isEmpty
                    ? question
                    : "What made you want this: “\(season.motive.trimmed)” \(question)"
            } else if let season, !season.mindset.trimmed.isEmpty, !Care.isNeeded(for: season.mindset) {
                content.title = season.mindset.trimmed
                content.body = season.lookingOutFor.trimmed.isEmpty ? "How does this season feel lately?" : "“\(season.lookingOutFor.trimmed)” How has it felt lately?"
            } else if showsWords, !ProfileStore.shared.fullLife.isEmpty {
                content.title = "A full life, in your words"
                content.body = "“\(ProfileStore.shared.fullLife)” \(question)"
            } else {
                content.title = "A quiet moment"
                content.body = "Your words are here whenever you want them."
            }
        }
        // In the first weeks, one that's going out anyway carries the habit's
        // words above its own. It never adds one.
        if showsWords, note.kind == .set || note.kind == .carry, let habit = habitWords(on: note.date) { content.title = habit }
        return content
    }

    private func habitWords(on date: Date) -> String? {
        let all = (try? container?.mainContext.fetch(FetchDescriptor<Note>())) ?? []
        guard let habit = Habit.growing(in: all)?.habit, habit.isReminded(on: date), !Care.isNeeded(for: habit.words) else { return nil }
        return habit.words
    }

    var openSeason: Season? {
        let newestFirst = FetchDescriptor<Season>(sortBy: [SortDescriptor(\.startedAt, order: .reverse)])
        return try? container?.mainContext.fetch(newestFirst).first { $0.endedAt == nil }
    }

    private static func dayKey(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    // MARK: Mac unlock

    /// Called when the Mac is unlocked, wakes, or logs in. Acts once per day,
    /// week or month, if the person asked to be notified and hasn't set an
    /// intention yet. After three with nothing written, it stops too.
    func startOfDayDetected() async {
        #if DEBUG
        await FullView.shared.endIfNewDay()
        #endif
        guard !Keeping.isFullView else { return }
        let frequency = Frequency.saved
        guard !isHeld, frequency.isRegular, defaults.bool(forKey: SettingsKey.nudgeOnUnlock), !isSet,
              defaults.integer(forKey: SettingsKey.nudgesSinceHere) < ReminderPlan.limit,
              // Once a week or a few times a week keeps to those days here too.
              frequency == .rhythm || currentPlan.hasNote(on: Date()),
              let interval = Rhythm.saved.interval(containing: Date()) else { return }
        if let last = defaults.object(forKey: SettingsKey.lastNudgeAt) as? Date, interval.holds(last) { return }
        if defaults.bool(forKey: SettingsKey.limitToMorning) {
            let hour = Calendar.current.component(.hour, from: Date())
            let start = defaults.integer(forKey: SettingsKey.morningStartHour)
            let end = defaults.integer(forKey: SettingsKey.morningEndHour)
            guard hour >= start && hour < end else { return }
        }

        defaults.set(Date(), forKey: SettingsKey.lastNudgeAt)
        defaults.set(defaults.integer(forKey: SettingsKey.nudgesSinceHere) + 1, forKey: SettingsKey.nudgesSinceHere)

        if defaults.bool(forKey: SettingsKey.unlockOpensPractice) {
            open(.practice)
        } else {
            // This is the Mac's note for the day, so a page can take its place.
            let page = carriedPages(in: [.init(kind: .set, date: Date().addingTimeInterval(1))])[0]
            let note = ReminderPlan.Note(kind: .set, date: Date())
            let question = page == nil ? monthQuestion(for: note) : nil
            let prefix = page != nil ? Self.pagePrefix : (question != nil ? Self.monthPrefix : "unlock-")
            let request = UNNotificationRequest(identifier: prefix + Self.dayKey(Date()),
                                                content: page.map { content(for: $0) } ?? question.map { content(asking: $0) } ?? content(for: note),
                                                trigger: nil)
            try? await center.add(request)
        }
    }

    func open(_ sheet: AppSheet) {
        // Never swap away something the person is in the middle of writing.
        if AppState.shared.sheet == nil, !isHeld { AppState.shared.sheet = sheet }
        showWindow()
    }

    private func showWindow() {
        #if os(macOS)
        NotificationCenter.default.post(name: .openMainWindow, object: nil)
        NSApp.activate()
        #endif
    }

    /// Goes where a tapped notification points.
    private func answer(_ id: String) async {
        // One that was tapped during a turn opens the turn and nothing else.
        guard !isHeld else { return showWindow() }
        #if DEBUG
        // It's about the person's own pages, so that's where it goes.
        await FullView.shared.turnOff()
        #endif
        switch id.split(separator: "-").first.map(String.init) {
        case "page":
            // Straight to the question, unless they're in the middle of something.
            if AppState.shared.asking == nil { AppState.shared.asking = waitingPages.first { $0.day <= Date() }?.note?.persistentModelID }
            AppState.shared.section = .today
            showWindow()
        case ReminderPlan.Kind.close.rawValue:
            open(.close)
        case ReminderPlan.Kind.quiet.rawValue:
            AppState.shared.openSeason()
            showWindow()
        case ReminderPlan.Kind.carry.rawValue, "month":
            AppState.shared.section = .today
            showWindow()
        default:
            open(.practice)
        }
    }

    // MARK: UNUserNotificationCenterDelegate

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        await MainActor.run { Reminders.shared.isHeld } ? [] : [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        let id = response.notification.request.identifier
        await Reminders.shared.answer(id)
    }
}
