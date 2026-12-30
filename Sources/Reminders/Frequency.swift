import Foundation

extension SettingsKey {
    static let frequency = "notificationFrequency"
    /// The day for "Once a week".
    static let notifyWeekday = "notifyWeekday"
    /// Whether notifications may quote the person's own words.
    static let showsWords = "notificationsShowWords"
    /// When the person last wrote something, or last chose how to be notified.
    static let lastHereAt = "lastHereAt"
    /// Times the Mac opened the practice or sent a note since then.
    static let nudgesSinceHere = "nudgesSinceHere"
}

/// How often Lifeform may send a notification. It's the person's choice and
/// separate from their rhythm, which is how often they practice.
enum Frequency: String, Identifiable {
    case daily, several, weekly
    /// The start and the end of each day, week or month.
    case rhythm
    /// One note, only after they've gone quiet.
    case quiet
    case never

    var id: String { rawValue }

    static var saved: Frequency {
        let saved = Frequency(rawValue: UserDefaults.standard.string(forKey: SettingsKey.frequency) ?? "") ?? .never
        return options(for: Rhythm.saved).contains(saved) ? saved : .never
    }

    /// From most to least. In their own time there's no start or end to mark,
    /// and nothing counts as quiet.
    static func options(for rhythm: Rhythm) -> [Frequency] {
        switch rhythm {
        case .daily: [.rhythm, .daily, .several, .weekly, .quiet, .never]
        case .weekly: [.daily, .several, .rhythm, .weekly, .quiet, .never]
        case .monthly: [.daily, .several, .weekly, .rhythm, .quiet, .never]
        case .own: [.daily, .several, .weekly, .never]
        }
    }

    /// Where the choice starts for someone new.
    static func suggested(for rhythm: Rhythm) -> Frequency { rhythm == .own ? .never : .rhythm }

    /// Whether it sends more than the one note after a quiet stretch.
    var isRegular: Bool { self != .quiet && self != .never }

    func title(for rhythm: Rhythm) -> String {
        switch self {
        case .rhythm:
            switch rhythm {
            case .daily, .own: "Twice a day"
            case .weekly: "Twice a week"
            case .monthly: "Twice a month"
            }
        case .daily: "Once a day"
        case .several: "A few times a week"
        case .weekly: "Once a week"
        case .quiet: "Only if I go quiet"
        case .never: "Never"
        }
    }

    func detail(for rhythm: Rhythm) -> String {
        switch self {
        case .rhythm:
            switch rhythm {
            case .daily, .own: "Morning and evening"
            case .weekly: "To set an intention, and to look back"
            case .monthly: "When the month begins, and as it ends"
            }
        case .daily: "At a time you choose"
        case .several: "Monday, Wednesday and Friday"
        case .weekly: "On a day you choose"
        case .quiet: "One note with your own reason, then nothing"
        case .never: "No notifications. You come to it"
        }
    }
}

/// Works out which notifications to send, from what the person chose and where
/// they are. It only plans, so nothing here touches the system.
struct ReminderPlan {
    enum Kind: String {
        /// Nothing is set yet.
        case set = "morning"
        /// An intention is being lived, with time still to go.
        case carry
        /// Time to look back on it.
        case close
        /// They've been away a while.
        case quiet
    }

    struct Note {
        let kind: Kind
        let date: Date
    }

    var frequency: Frequency
    var rhythm: Rhythm
    /// When they last wrote, or last changed these choices.
    var since: Date
    var lastSetAt: Date?
    var hasOpenIntention: Bool
    var hour: Int
    var minute: Int
    var lookBackHour: Int
    var lookBackMinute: Int
    var weekday: Int
    var lookBackWeekday: Int
    /// On a Mac that opens the practice at the first unlock, that takes the
    /// place of a note to set an intention.
    var skipsSetting = false

    /// After this many in a row with nothing written, the regular ones stop.
    static let limit = 3

    private var calendar: Calendar { .current }

    /// Regular notes counted from when they last wrote. Writing starts the
    /// count again, so three that bring nothing are the last. Bringing back an
    /// intention asks for no answer, so it isn't counted.
    var regular: [Note] {
        guard frequency.isRegular else { return [] }
        var notes: [Note] = []
        var asked = 0
        let start = calendar.startOfDay(for: since)
        for offset in 0..<130 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { break }
            for (date, isLookBack) in times(on: day) where date > since {
                guard let kind = kind(at: date, isLookBack: isLookBack) else { continue }
                notes.append(Note(kind: kind, date: date))
                if kind != .carry { asked += 1 }
                if asked == Self.limit { return notes }
            }
        }
        return notes
    }

    /// One note once they've gone quiet for their rhythm.
    var quiet: Note? {
        guard frequency != .never else { return nil }
        let days: Int
        switch rhythm {
        case .daily: days = 7
        case .weekly: days = 21
        case .monthly: days = 60
        case .own: return nil
        }
        // Never before the regular ones have finished.
        let earliest = max(calendar.date(byAdding: .day, value: days, to: since) ?? since,
                           regular.last?.date.addingTimeInterval(86_400) ?? since)
        return at(hour, minute, on: earliest).map { Note(kind: .quiet, date: $0) }
    }

    func hasNote(on day: Date) -> Bool { !times(on: day).isEmpty }

    /// The times on one day, and whether each is the one for looking back.
    private func times(on day: Date) -> [(Date, Bool)] {
        let first = at(hour, minute, on: day).map { ($0, false) }
        let weekdayNow = calendar.component(.weekday, from: day)
        switch frequency {
        case .rhythm:
            guard let interval = rhythm.interval(containing: day) else { return [] }
            let second = at(lookBackHour, lookBackMinute, on: day).map { ($0, true) }
            var found: [(Date, Bool)?] = []
            if calendar.isDate(day, inSameDayAs: interval.start) { found.append(first) }
            if calendar.isDate(day, inSameDayAs: lookBackDay(in: interval)) { found.append(second) }
            return found.compactMap { $0 }.sorted { $0.0 < $1.0 }
        case .daily: return [first].compactMap { $0 }
        case .several: return [2, 4, 6].contains(weekdayNow) ? [first].compactMap { $0 } : []
        case .weekly: return weekdayNow == weekday ? [first].compactMap { $0 } : []
        case .quiet, .never: return []
        }
    }

    /// What fits at that moment, or nil when there's nothing worth sending.
    private func kind(at date: Date, isLookBack: Bool) -> Kind? {
        guard rhythm != .own else { return hasOpenIntention ? .close : .set }
        let isSet = lastSetAt.flatMap { rhythm.interval(containing: $0) }?.holds(date) ?? false
        guard isSet else { return isLookBack || skipsSetting ? nil : .set }
        guard hasOpenIntention else { return nil }
        if frequency == .rhythm { return isLookBack ? .close : nil }
        if rhythm == .daily { return calendar.component(.hour, from: date) >= 15 ? .close : nil }
        return isTimeToLookBack(date) ? .close : .carry
    }

    /// On the day they chose, or at the last chance before the next one begins.
    private func isTimeToLookBack(_ date: Date) -> Bool {
        guard let interval = rhythm.interval(containing: date) else { return true }
        if calendar.isDate(date, inSameDayAs: lookBackDay(in: interval)) { return true }
        for offset in 1...7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: date) else { continue }
            if let next = times(on: day).first { return !interval.holds(next.0) }
        }
        return true
    }

    private func lookBackDay(in interval: DateInterval) -> Date {
        switch rhythm {
        case .weekly:
            (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: interval.start) }
                .first { calendar.component(.weekday, from: $0) == lookBackWeekday } ?? interval.start
        case .monthly:
            calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.start
        case .daily, .own:
            interval.start
        }
    }

    private func at(_ hour: Int, _ minute: Int, on day: Date) -> Date? {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)
    }
}
