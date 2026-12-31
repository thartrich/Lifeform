import Foundation

/// How often someone works with Lifeform. The loop is the same at every
/// rhythm: set an intention, live it, look back. Only its length changes.
enum Rhythm: String, CaseIterable, Identifiable {
    case daily, weekly, monthly, own

    var id: String { rawValue }

    static var saved: Rhythm {
        Rhythm(rawValue: UserDefaults.standard.string(forKey: SettingsKey.rhythm) ?? "") ?? .daily
    }

    var title: String {
        switch self {
        case .daily: "Daily"
        case .weekly: "Weekly"
        case .monthly: "Monthly"
        case .own: "In my own time"
        }
    }

    var detail: String {
        switch self {
        case .daily: "Each morning, with an evening close"
        case .weekly: "One intention, one look back"
        case .monthly: "One intention for the month"
        case .own: "Whenever you want one"
        }
    }

    /// Finishes "…to set ___ in motion".
    var span: String {
        switch self {
        case .daily: "today"
        case .weekly: "this week"
        case .monthly: "this month"
        case .own: "what's next"
        }
    }

    func intentionPrompt(daily: String) -> String {
        switch self {
        case .daily: daily
        case .weekly: "What one intention will you carry into this week?"
        case .monthly: "What one intention will you carry into this month?"
        case .own: "What one intention will you carry from here?"
        }
    }

    /// The button that opens the practice.
    var practiceTitle: String {
        switch self {
        case .daily: "Today's practice"
        case .weekly: "This week's practice"
        case .monthly: "This month's practice"
        case .own: "Practice"
        }
    }

    var closeTitle: String {
        switch self {
        case .daily: "Close the day"
        case .weekly: "Close the week"
        case .monthly: "Close the month"
        case .own: "Look back"
        }
    }

    var closedTitle: String {
        switch self {
        case .daily: "The day is closed."
        case .weekly: "The week is closed."
        case .monthly: "The month is closed."
        case .own: "Looked back."
        }
    }

    /// The day, week or month around a date. Weeks begin on the day the person
    /// sets their intention. nil when they work in their own time.
    func interval(containing date: Date) -> DateInterval? {
        var calendar = Calendar.current
        switch self {
        case .daily:
            return calendar.dateInterval(of: .day, for: date)
        case .weekly:
            let weekday = UserDefaults.standard.integer(forKey: SettingsKey.setWeekday)
            calendar.firstWeekday = (1...7).contains(weekday) ? weekday : 2
            return calendar.dateInterval(of: .weekOfYear, for: date)
        case .monthly:
            return calendar.dateInterval(of: .month, for: date)
        case .own:
            return nil
        }
    }

    /// The entry someone is living now. Entries come newest first.
    func current(in entries: [Entry]) -> Entry? {
        guard let interval = interval(containing: Date()) else {
            return entries.first.flatMap { $0.isClosed ? nil : $0 }
        }
        return entries.first { interval.holds($0.date) }
    }
}
