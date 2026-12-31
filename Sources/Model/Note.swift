import Foundation
import SwiftData

/// Something said on Today, word for word. It's saved the moment it's sent,
/// and waits on Today until the person says where it goes.
@Model
final class Note {
    var text: String = ""
    var createdAt: Date = Date()
    /// When the person kept it in their Log. nil while it waits.
    var keptAt: Date?
    /// What it's about, if they said.
    var areas: [String] = []

    // Everything below is for a note that became something to keep going with.
    // It's all empty on any other note, and on notes from earlier versions.

    /// When it became a page of its own. nil for a plain note.
    var pageSince: Date?
    /// The answers, encoded.
    private var saidData: Data?
    /// The one small step. A new one takes its place.
    var step: String = ""
    /// The day Today brings it back. nil leaves it waiting on its page.
    var askAt: Date?
    /// How often Today offered it since it was last picked up.
    var passes: Int = 0
    var restingSince: Date?
    var finishedAt: Date?
    /// An answer that's typed and not kept yet.
    var draft: String = ""
    /// The question picked to come next and the words it follows from, so it
    /// stays the same after a look elsewhere. Empty until one is picked.
    var pickedQuestion: String = ""
    var pickedQuote: String = ""
    /// How a season, an activity or an evening remembers this page.
    var key: String = ""
    /// Made for a season's commitment, so it isn't something said on Today.
    var isFromSeason: Bool = false
    /// Apple Intelligence read it as a feeling, so the questions start there.
    var opensWithFeeling: Bool = false

    /// A line of the Log saying they sat down with a joint page that day.
    /// Nothing anyone said there is copied here.
    var jointKey: String = ""

    // A milestone: the day it happened, the page it came from and what made
    // it possible. See Growing/Milestones.swift.
    var milestoneOn: Date?
    var milestoneOf: String = ""
    var madePossible: String = ""
    /// The moment this page is looking out for, named ahead.
    var lookingOutFor: String = ""
    /// The season this milestone was ahead for, and the seasons this page
    /// helps with. See Season/SeasonHelp.swift.
    var milestoneSeason: String = ""
    var helpsRaw: String = ""

    /// What was said last when they passed on a next step here, so the same one
    /// isn't offered again. See Growing/NextStep.swift.
    var passedOn: String = ""

    /// The place and evening they chose for a step, encoded, and the step they
    /// didn't want places for. See Nearby/Outing.swift.
    private var planData: Data?
    var nearbyPassed: String = ""

    /// The habit growing here and the ones that became theirs, encoded.
    private var habitData: Data?

    init(_ text: String, createdAt: Date = Date()) {
        self.text = text
        self.createdAt = createdAt
    }

    /// Oldest first.
    var said: [Said] {
        get { saidData.flatMap { try? JSONDecoder().decode([Said].self, from: $0) } ?? [] }
        set { saidData = try? JSONEncoder().encode(newValue) }
    }

    var plan: OutingPlan? {
        get { planData.flatMap { try? JSONDecoder().decode(OutingPlan.self, from: $0) } }
        set { planData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }

    var habits: [Habit] {
        get { habitData.flatMap { try? JSONDecoder().decode([Habit].self, from: $0) } ?? [] }
        set { habitData = newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue) }
    }
}

/// A note that became a page: first words, answers and one small step.
extension Note {
    var isPage: Bool { pageSince != nil }
    var isUnderway: Bool { isPage && restingSince == nil && finishedAt == nil }
    var isResting: Bool { isPage && restingSince != nil && finishedAt == nil }

    /// "Under way since December 30"
    var standing: String {
        func since(_ words: String, _ date: Date) -> String { "\(words) \(date.formatted(.dateTime.month(.wide).day()))" }
        if let finishedAt { return since("Finished", finishedAt) }
        if let restingSince { return since("Resting since", restingSince) }
        return since("Under way since", pageSince ?? createdAt)
    }

    var nextAsk: Ask {
        if let last = lastAnswer {
            // A step that became a habit isn't asked about again.
            return last.ask.isStep && step.isEmpty ? .fit : Ask.next(after: last.ask)
        }
        return opensWithFeeling || Feeling.isMain(in: text) ? .feel : .want
    }

    func keepGoing() {
        if keptAt == nil { keptAt = Date() }
        if pageSince == nil { pageSince = Date() }
        if key.isEmpty { key = UUID().uuidString }
        restingSince = nil
        finishedAt = nil
        passes = 0
    }

    /// Back to a plain note. What was said stays with it.
    func stopBeingPage() {
        pageSince = nil
        askAt = nil
        draft = ""
        pickedQuestion = ""
        pickedQuote = ""
    }

    /// Keeps an answer. Picking it up settles whatever day it was waiting for.
    func answer(_ words: String, to ask: Ask, question: String, quote: String? = nil, again: AskAgain) {
        said.append(Said(ask: ask, question: question, text: words, quote: quote))
        draft = ""
        pickedQuestion = ""
        pickedQuote = ""
        passes = 0
        askAt = nil
        guard ask.isStep else { return }
        step = words
        askAt = again.date()
    }

    static let carriedQuestion = "Did you carry it?"

    /// The evening's answer about a step that was carried. Changing it later
    /// changes it here, and the day it asks again stays as it was.
    func carried(_ words: String, on day: Date) {
        var all = said
        if let index = all.firstIndex(where: { $0.question == Self.carriedQuestion && $0.date == day }) {
            all[index].text = words
        } else {
            all.append(Said(date: day, ask: .how, question: Self.carriedQuestion, text: words, quote: step.isEmpty ? nil : step))
            pickedQuestion = ""
            pickedQuote = ""
        }
        said = all
    }

    /// Ready to come back on Today. After three passes it stays on its page.
    func isReady(_ now: Date = Date()) -> Bool {
        guard isUnderway, passes < 3, let nextDay else { return false }
        return nextDay <= now
    }

    /// Not today, so tomorrow at the earliest.
    func pass(_ now: Date = Date(), calendar: Calendar = .current) {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))
        passes += 1
        if habitIsDue(now) {
            habits = habits.map { habit in
                var habit = habit
                if habit.mineSince == nil { habit.askAt = tomorrow }
                return habit
            }
            guard let askAt, askAt <= now else { return }
        }
        askAt = tomorrow
    }
}

/// One line of the Log: a practice, a note, or a week of how a season felt.
enum LogItem: Hashable, Identifiable {
    case entry(Entry)
    case note(Note)
    case felt(FeltWeek)

    var id: Self { self }

    var date: Date {
        switch self {
        case .entry(let entry): entry.date
        case .note(let note): note.day
        case .felt(let week): week.date
        }
    }

    var areas: [String] {
        switch self {
        case .entry(let entry): entry.areas
        case .note(let note): note.areas
        case .felt(let week): week.season.areas
        }
    }

    var isMilestone: Bool {
        if case .note(let note) = self { return note.isMilestone }
        return false
    }

    /// Newest first. A note that's still waiting on Today isn't in the Log yet.
    static func all(_ entries: [Entry], _ notes: [Note], _ seasons: [Season] = []) -> [LogItem] {
        let kept = notes.filter { $0.keptAt != nil && !$0.isFromSeason }
        return (entries.map(LogItem.entry) + kept.map(LogItem.note) + seasons.flatMap { $0.feltWeeks() }.map(LogItem.felt)).sorted { $0.date > $1.date }
    }
}
