import Foundation
import SwiftData

/// One spoken answer inside a morning entry. The principle's text is copied in,
/// so old entries still read correctly after the creed is revised.
struct Answer: Codable, Hashable {
    var principleID: String
    var principleTitle: String
    var line: String
    var question: String
    var text: String
}

/// One practice: the answers, the intention, and later the look back.
@Model
final class Entry {
    var date: Date = Date()
    var answers: [Answer] = []
    var intention: String = ""
    var durationSeconds: Int = 0

    // The look back. Empty until the person closes the day, week or month.
    var closedAt: Date?
    var carriedRaw: String = ""
    var gave: String = ""
    var drained: String = ""
    /// The life areas this time touched, by name. A record, never a rating.
    var areas: [String] = []

    var isClosed: Bool { closedAt != nil }
    var carried: Carried? {
        get { Carried(rawValue: carriedRaw) }
        set { carriedRaw = newValue?.rawValue ?? "" }
    }

    init(date: Date, answers: [Answer], intention: String, durationSeconds: Int) {
        self.date = date
        self.answers = answers
        self.intention = intention
        self.durationSeconds = durationSeconds
    }
}

/// Whether the intention was carried, in the person's own judgement.
enum Carried: String, CaseIterable, Identifiable, Codable {
    case yes, partly, no

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

/// A time in someone's life that they name, holding one commitment.
@Model
final class Season {
    var name: String = ""
    var startedAt: Date = Date()
    /// In the person's own words. "March or April" is precise enough.
    var roughEnd: String = ""
    var commitment: String = ""
    /// What makes the person want it, in their own words. Often empty.
    var motive: String = ""
    /// The smallest version that still counts.
    var smallest: String = ""
    var servesPrincipleID: String = ""
    var changes: [FormChange] = []
    var endedAt: Date?

    init(name: String, startedAt: Date = Date(), roughEnd: String = "", commitment: String = "",
         smallest: String = "", servesPrincipleID: String = "") {
        self.name = name
        self.startedAt = startedAt
        self.roughEnd = roughEnd
        self.commitment = commitment
        self.smallest = smallest
        self.servesPrincipleID = servesPrincipleID
    }

    var title: String { name.isEmpty ? "This season" : name }

    var span: String {
        let start = startedAt.formatted(.dateTime.month(.wide))
        if let endedAt { return "\(start) to \(endedAt.formatted(.dateTime.month(.wide).year()))" }
        return roughEnd.isEmpty ? "Since \(start)" : "\(start) to \(roughEnd)"
    }
}

/// One time through a workbook activity. It keeps its questions with the
/// answers, so old pages still read correctly if the wording changes.
@Model
final class WorkbookPage {
    var activityRaw: String = Activity.whereIStand.rawValue
    var startedAt: Date = Date()
    var updatedAt: Date = Date()
    var answers: [PageAnswer] = []
    var smallTry: String = ""
    /// When the person chose to keep it. Until then it waits to be picked up.
    var keptAt: Date?

    var activity: Activity { Activity(rawValue: activityRaw) ?? .whereIStand }

    /// The first words on the page.
    var excerpt: String {
        let written = answers.filter { $0.id != "commitment" }.map(\.text.trimmed).first { !$0.isEmpty }
        return written ?? smallTry.trimmed
    }

    init(activity: Activity) {
        self.activityRaw = activity.rawValue
    }
}

/// A commitment that took a new form, with the person's reason.
struct FormChange: Codable, Hashable {
    var date: Date
    var from: String
    var to: String
    var reason: String
}

/// A saved Apple Intelligence reflection for a day, week or month.
@Model
final class PeriodReflection {
    var periodRaw: String = Period.day.rawValue
    var start: Date = Date()
    var createdAt: Date = Date()
    var entryCount: Int = 0
    var summary: String = ""
    var themes: [String] = []
    var invitation: String = ""

    init(period: Period, start: Date, entryCount: Int, summary: String, themes: [String], invitation: String) {
        self.periodRaw = period.rawValue
        self.start = start
        self.createdAt = Date()
        self.entryCount = entryCount
        self.summary = summary
        self.themes = themes
        self.invitation = invitation
    }
}

enum Period: String, CaseIterable, Identifiable, Codable {
    case day, week, month

    var id: String { rawValue }

    var title: String {
        switch self {
        case .day: "Day"
        case .week: "Week"
        case .month: "Month"
        }
    }

    var component: Calendar.Component {
        switch self {
        case .day: .day
        case .week: .weekOfYear
        case .month: .month
        }
    }

    func interval(containing date: Date, calendar: Calendar = .current) -> DateInterval {
        calendar.dateInterval(of: component, for: date) ?? DateInterval(start: date, duration: 86_400)
    }

    func shift(_ date: Date, by value: Int, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: component, value: value, to: date) ?? date
    }

    func label(for interval: DateInterval) -> String {
        switch self {
        case .day:
            return interval.start.formatted(.dateTime.weekday(.wide).month(.wide).day())
        case .week:
            let end = interval.end.addingTimeInterval(-1)
            return "\(interval.start.formatted(.dateTime.month(.abbreviated).day())) – \(end.formatted(.dateTime.month(.abbreviated).day()))"
        case .month:
            return interval.start.formatted(.dateTime.month(.wide).year())
        }
    }
}

extension DateInterval {
    /// Half-open containment, so a midnight entry belongs to one day only.
    func holds(_ date: Date) -> Bool { date >= start && date < end }
}
