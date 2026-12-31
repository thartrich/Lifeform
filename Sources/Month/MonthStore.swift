import Foundation
import Observation
import SwiftData

/// The guided month under way, if there is one. Everything written in it is on
/// a page, so leaving loses nothing.
@MainActor
@Observable
final class MonthStore {
    static var shared: MonthStore { Keeping.pick(own) { MonthStore(in: Keeping.defaults) } }
    private static let own = MonthStore(in: .standard)

    private static let key = "guidedMonth"

    private(set) var month: Month? {
        didSet { if month != oldValue { save() } }
    }
    /// They just left, so Today says where everything is.
    var hasLeft = false
    @ObservationIgnored private let defaults: UserDefaults

    private init(in defaults: UserDefaults) {
        self.defaults = defaults
        month = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(Month.self, from: $0) }
    }

    private func save() { defaults.set(month.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.key) }

    func change(_ edit: (inout Month) -> Void) {
        guard var next = month else { return }
        edit(&next)
        next.touchedAt = Date()
        month = next
    }

    // MARK: Beginning

    /// What was said in the opening, on a page of its own. nil when nothing was.
    @discardableResult
    static func keep(_ draft: MonthDraft, in context: ModelContext) -> Note? {
        let words = draft.words.trimmed
        let reply = draft.reply.trimmed
        guard draft.hasSaidSomething else { return nil }
        let note = Note(words.isEmpty ? reply : words)
        note.areas = draft.area.map { [$0] } ?? []
        note.keepGoing()
        if !words.isEmpty, !reply.isEmpty, let question = draft.question {
            note.said = [Said(ask: .behind, question: question, text: reply, quote: draft.lead)]
        }
        context.insert(note)
        try? context.save()
        return note
    }

    func begin(_ draft: MonthDraft, isFirst: Bool, in context: ModelContext) {
        let note = Self.keep(draft, in: context)
        guard let new = draft.month(isFirst: isFirst, pageKey: note?.key ?? "", rhythm: .saved, frequency: .saved, now: Date()) else { return }
        month = new
        defaults.set(new.pace.rhythm.rawValue, forKey: SettingsKey.rhythm)
        defaults.set((draft.reminds ? Frequency.rhythm : .never).rawValue, forKey: SettingsKey.frequency)
        // Asks the system for permission only when they want reminders.
        Task { await Reminders.shared.frequencyChanged() }
    }

    // MARK: Its page

    func page(in notes: [Note]) -> Note? {
        guard let key = month?.pageKey, !key.isEmpty else { return nil }
        return notes.first { $0.isPage && $0.key == key }
    }

    /// Keeps an answer on the month's page, which begins with the first one
    /// when nothing was said before.
    @discardableResult
    func answer(_ words: String, to question: String, quote: String?, in notes: [Note], context: ModelContext) -> Note? {
        guard let month else { return nil }
        let note: Note
        if let page = page(in: notes) {
            note = page
            note.said.append(Said(ask: .month, question: question, text: words, quote: quote))
        } else {
            note = begin(with: words, in: context)
        }
        change {
            $0.answered(question, now: Date())
            $0.pageKey = note.key
        }
        try? context.save()
        if !Care.isNeeded(for: words) { choose(after: words, about: note.text, hasTried: MonthFacts.hasTried(note, since: month.startedAt)) }
        return note
    }

    /// Apple Intelligence picks which of the questions left follows best.
    /// Without it, they come in order.
    private func choose(after answer: String, about first: String, hasTried: Bool) {
        guard let month, Placer.unavailableReason == nil else { return }
        let left = month.questions(hasTried: hasTried)
        guard left.count > 1 else { return }
        Task {
            guard let next = await Placer.next(about: first, answer: answer, questions: left), left.indices.contains(next.index),
                  // Nothing has moved on in the meantime.
                  self.month?.asked == month.asked, self.month?.part == month.part, self.month?.turn == month.turn else { return }
            self.month?.picked = left[next.index]
            self.month?.quote = next.quote ?? ""
            await Reminders.shared.reschedule()
        }
    }

    /// Another in place of this one, or the next without waiting a day.
    func anotherQuestion(skips: Bool = true) {
        change {
            if skips { $0.turn += 1 } else { $0.turnSince = Date() }
            $0.answeredAt = nil
        }
        Task { await Reminders.shared.reschedule() }
    }

    /// They're here, so a quiet stretch starts from today.
    func seen(_ now: Date = Date()) {
        guard let month, !month.hasBeenAway(now), !Calendar.current.isDate(month.touchedAt, inSameDayAs: now) else { return }
        self.month?.touchedAt = now
    }

    /// The small step, on the same page.
    @discardableResult
    func keepStep(_ words: String, question: String, quote: String?, again: AskAgain, in notes: [Note], context: ModelContext) -> Note? {
        guard month != nil else { return nil }
        let note = page(in: notes) ?? begin(with: words, in: context)
        if !note.isUnderway { note.keepGoing() }
        note.answer(words, to: .step, question: question, quote: quote, again: again)
        change { $0.pageKey = note.key }
        try? context.save()
        return note
    }

    private func begin(with words: String, in context: ModelContext) -> Note {
        let note = Note(words)
        note.areas = month?.area.map { [$0] } ?? []
        note.keepGoing()
        context.insert(note)
        return note
    }

    /// Another part of life, on the page too.
    func turn(to area: String, in notes: [Note]) {
        page(in: notes)?.areas = [area]
        change {
            $0.area = area
            $0.settledArea = true
        }
    }

    // MARK: Moving

    /// On to the next part. Reminders ease off after the first.
    func goOn() {
        guard let month else { return }
        let before = Frequency.saved
        let after = Month.eased(before, pace: month.pace, leaving: month.part)
        change { $0.goOn(now: Date()) }
        if after != before { defaults.set(after.rawValue, forKey: SettingsKey.frequency) }
        Reminders.shared.markHere()
    }

    /// Reminders never go up with it, so a pace that asks for more keeps them
    /// as few as they are.
    func setPace(_ pace: MonthPace) {
        guard let month, month.pace != pace else { return }
        let reminds = Frequency.saved != .never
        defaults.set(pace.rhythm.rawValue, forKey: SettingsKey.rhythm)
        let frequency: Frequency = !reminds ? .never : (pace == .weekly ? .rhythm : .daily)
        defaults.set(frequency.rawValue, forKey: SettingsKey.frequency)
        change {
            $0.pace = pace
            $0.turnSince = Date()
        }
        Reminders.shared.markHere()
    }

    /// Leaves it where it is. Rhythm and reminders go back to how they were.
    func leave() {
        guard let month else { return }
        end(rhythm: Rhythm(rawValue: month.rhythmBefore) ?? .daily)
        hasLeft = true
    }

    /// The end, with how they'd like to go on.
    func end(rhythm: Rhythm) {
        guard let month else { return }
        let before = Frequency(rawValue: month.frequencyBefore) ?? .never
        self.month = nil
        defaults.set(rhythm.rawValue, forKey: SettingsKey.rhythm)
        defaults.set((Frequency.options(for: rhythm).contains(before) ? before : .never).rawValue, forKey: SettingsKey.frequency)
        Task { await Reminders.shared.frequencyChanged() }
    }

    // MARK: For reminders

    /// The question for a reminder on a day, when there's one to carry.
    func question(on date: Date, in notes: [Note]) -> String? {
        month?.question(on: date, hasTried: MonthFacts.hasTried(page(in: notes), since: month?.startedAt))
    }
}

/// What the rest of Lifeform already holds, so nothing is asked again.
@MainActor
enum MonthFacts {
    static func find(for month: Month, page: Note?, pages: [WorkbookPage], season: Season?) -> Month.Facts {
        // Something kept shortly before the month counts too.
        let from = month.startedAt.addingTimeInterval(-14 * 86_400)
        func hasKept(_ activity: Activity) -> Bool {
            pages.contains { $0.activityRaw == activity.id && ($0.keptAt ?? .distantPast) >= from }
        }
        let placed = AreaStore.shared.all.compactMap { area in LifePlaces.shared.closeness(of: area).map { (area: area, closeness: $0) } }
        return Month.Facts(
            hasStood: hasKept(.whereIStand),
            hasDoneActivity: hasKept(activity(for: month.area)),
            furthest: Month.furthest(in: placed, besides: month.area),
            hasStep: hasStep(page, since: month.startedAt),
            hasTried: hasTried(page, since: month.startedAt),
            // One they began since, or one they had and said is still right.
            hasSeason: season.map { !($0.commitment + $0.lookingOutFor + $0.mindset).trimmed.isEmpty && ($0.startedAt >= month.startedAt || month.settledSeason || (!month.pageKey.isEmpty && $0.pageKey == month.pageKey)) } ?? false)
    }

    /// The activity for a part of life. Areas people add get one that suits any.
    static func activity(for area: String?) -> Activity {
        Activity.offered.first { $0.area != nil && $0.area == area } ?? .mineToMove
    }

    static func hasStep(_ page: Note?, since start: Date) -> Bool {
        step(page, since: start) != nil
    }

    static func step(_ page: Note?, since start: Date) -> Said? {
        page?.said.first { $0.ask.isStep && $0.date >= start }
    }

    /// They've said how a step went.
    static func hasTried(_ page: Note?, since start: Date?) -> Bool {
        guard let page, let start, let step = step(page, since: start) else { return false }
        return page.said.contains { ($0.ask == .how || $0.ask == .habit) && $0.date >= step.date }
    }
}
