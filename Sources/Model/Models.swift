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
    /// The page the intention came from, when it was a small step.
    var pageKey: String = ""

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

/// What someone is working on in one part of their life for this time, from a
/// few months to a year. It holds how they want to feel, a line to carry, one
/// tiny habit and how it has felt so far. What they live by sits above it. See Season/SeasonPath.swift.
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
    /// A second principle it lives out, when they chose two.
    var alsoServesPrincipleID: String = ""
    var changes: [FormChange] = []
    var endedAt: Date?
    /// Set aside while another season is lived. It's picked up where it was.
    var restingSince: Date?
    /// The page the commitment lives on, and since when.
    var pageKey: String = ""
    var pageFrom: Date?
    /// How its declaration and what helps remember it. See Season/SeasonHelp.swift.
    var key: String = ""
    /// The declaration: how they want to feel. Empty once it's marked as true,
    /// or when they left it for later.
    var lookingOutFor: String = ""
    /// One line to carry, true even on a day they do nothing.
    var mindset: String = ""
    /// When they last felt a bit like the declaration, in their own words.
    var lastFelt: String = ""
    /// How it has felt along the way, and earlier wordings, encoded.
    private var feltData: Data?
    private var rewordedData: Data?
    /// The last time they looked back on a week, and the day they said not now.
    var lookedBackAt: Date?
    var lookBackPassedOn: Date?
    /// One area on each line. Plain text, so seasons saved before areas
    /// arrived open just as they were.
    private var areasRaw: String = ""
    private var restingRaw: String = ""

    /// The parts of life the commitment is for.
    var areas: [String] {
        get { areasRaw.split(separator: "\n").map(String.init) }
        set { areasRaw = newValue.joined(separator: "\n") }
    }
    /// The parts the person chose to let rest. Any other area is unmarked.
    var resting: [String] {
        get { restingRaw.split(separator: "\n").map(String.init) }
        set { restingRaw = newValue.joined(separator: "\n") }
    }

    /// Oldest first.
    var felt: [Felt] {
        get { feltData.flatMap { try? JSONDecoder().decode([Felt].self, from: $0) } ?? [] }
        set { feltData = newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue) }
    }
    var reworded: [Reworded] {
        get { rewordedData.flatMap { try? JSONDecoder().decode([Reworded].self, from: $0) } ?? [] }
        set { rewordedData = newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue) }
    }

    init(name: String, startedAt: Date = Date(), roughEnd: String = "", commitment: String = "",
         smallest: String = "", servesPrincipleID: String = "") {
        key = UUID().uuidString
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
        if let restingSince { return "Resting since \(restingSince.formatted(.dateTime.month(.wide).day()))" }
        return roughEnd.isEmpty ? "Since \(start)" : "\(start) to \(roughEnd)"
    }
}

/// One time through a workbook activity. It keeps its questions with the
/// answers, so old pages still read correctly if the wording changes.
@Model
final class WorkbookPage {
    var activityRaw: String = "whereIStand"
    var startedAt: Date = Date()
    var updatedAt: Date = Date()
    var answers: [PageAnswer] = []
    /// The board's cards, encoded. Empty on pages from before the boards, so
    /// adding it leaves everything already saved as it was.
    var boardData: Data?
    var smallTry: String = ""
    /// When the person chose to keep it. Until then it waits to be picked up.
    var keptAt: Date?
    /// The page it was started from. Its small step goes back there.
    var noteKey: String = ""
    /// The seasons it helps with. See Season/SeasonHelp.swift.
    var helpsRaw: String = ""

    var activity: Activity { Activity.known(activityRaw) }

    /// False on pages that hold only writing.
    var hasBoard: Bool { boardData != nil }

    /// The cards on its board, where the person put them.
    var items: [PageItem] {
        get { boardData.flatMap { try? JSONDecoder().decode([PageItem].self, from: $0) } ?? [] }
        set { boardData = try? JSONEncoder().encode(newValue) }
    }

    /// The first words on the page: something written, something chosen, or
    /// the cards themselves.
    var excerpt: String {
        let filled = answers.filter { $0.id != "commitment" && !$0.text.trimmed.isEmpty }
        if let written = filled.first(where: { !$0.isChoice }) { return written.text.trimmed }
        if !smallTry.trimmed.isEmpty { return smallTry.trimmed }
        if let chosen = filled.first { return chosen.text.trimmed }
        return items.map(\.text).joined(separator: ", ")
    }

    func contains(_ words: String) -> Bool {
        let all = [activity.title, smallTry] + answers.map(\.text) + items.map(\.text)
        return all.joined(separator: " ").localizedStandardContains(words)
    }

    init(activity: Activity) {
        self.activityRaw = activity.id
        self.items = []
    }
}

/// The owner's side of a joint page: what only they see. It sits in the
/// private store and knows the joint page by its key.
@Model
final class JointSide {
    var pageKey: String = ""
    /// Which part of the owner's life it is. Someone else's may differ.
    var areas: [String] = []
    /// The day Today brings it back.
    var askAt: Date?
    var passes: Int = 0
    var restingSince: Date?
    /// The owner's own unfinished answer, if they left partway.
    var draft: String = ""

    init(pageKey: String) { self.pageKey = pageKey }

    /// Not today, so tomorrow at the earliest.
    func pass(_ now: Date = Date(), calendar: Calendar = .current) {
        passes += 1
        askAt = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))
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
