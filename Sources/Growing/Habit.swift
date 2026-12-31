import Foundation

/// A micro habit: a small step that worked, made tiny and tied to a moment
/// the day already has. One grows at a time, across the whole life. There are
/// no days to keep up, so a quiet week changes nothing by itself.
struct Habit: Codable, Hashable, Identifiable {
    /// Their answer to "Does it happen without thinking?" The raw names are
    /// saved, so they never change.
    enum Ease: String, Codable, CaseIterable, Identifiable {
        case notReally, sometimes, justHappens

        var id: Self { self }

        var title: String {
            switch self {
            case .notReally: "Not really"
            case .sometimes: "Sometimes"
            case .justHappens: "It just happens"
            }
        }
    }

    var id = UUID()
    var moment: String
    var action: String
    var since: Date
    /// When it took the form it has now.
    var formSince: Date
    /// The day the question comes back.
    var askAt: Date?
    var ease: Ease?
    var easeOn: Date?
    /// When they first said it just happens, if they've said so ever since.
    var easySince: Date?
    /// Its page rests, or is finished.
    var pausedAt: Date?
    /// When it became theirs. Lifeform stops asking.
    var mineSince: Date?
    /// The last day "Did it" was tapped, only so Today can clear its line.
    ///
    /// This is the one place that decides what's remembered. A new tap takes
    /// its place, and `Note.forgetOldTap` clears it when the day is over. To
    /// keep the days, add an optional list beside it and fill it in `tapped`.
    var doneOn: Date?

    /// "After I pour my coffee, shoes on and out the door"
    var words: String { "After \(Self.plain(moment, without: ["after ", "when "])), \(Self.plain(action, without: ["then "]))" }

    func isDone(on day: Date = Date(), calendar: Calendar = .current) -> Bool {
        doneOn.map { calendar.isDate($0, inSameDayAs: day) } ?? false
    }

    /// A reminder that's already going out may carry its words for the first
    /// three weeks of each form. After that the moment is the reminder.
    func isReminded(on day: Date, calendar: Calendar = .current) -> Bool {
        guard let end = calendar.date(byAdding: .day, value: 21, to: calendar.startOfDay(for: formSince)) else { return false }
        return day < end && !isDone(on: day, calendar: calendar)
    }

    /// Their words, without the ones the sentence already has.
    static func plain(_ words: String, without starts: [String]) -> String {
        var plain = words.trimmingCharacters(in: .whitespacesAndNewlines)
        for start in starts where plain.lowercased().hasPrefix(start) { plain.removeFirst(start.count) }
        while let last = plain.last, ".,;".contains(last) { plain.removeLast() }
        return plain
    }

    static let question = Ask.habit.questions[0]
    static let yoursNow = "Yours now"
    static let easierQuestion = "What's made it easier?"

    /// The one that's growing now, by its page.
    static func growing(in notes: [Note]) -> Note? { notes.first { $0.isGrowing } }

    /// What someone can change about it, as the page tells it afterwards.
    enum Change: String {
        case smaller = "Made it smaller"
        case moved = "Tied it to another moment"
        case grown = "Let it grow"
        case changed = "Changed it"
    }

    /// What follows an answer.
    enum Next: Equatable {
        /// What's made it easier?
        case easier
        /// What would help?
        case help
        /// They've said it before, on this day. It can be theirs now.
        case mine(since: Date)
    }
}

extension Note {
    /// The one growing here, or waiting for its page to be picked up again.
    var habit: Habit? { habits.first { $0.mineSince == nil } }
    /// The ones that became theirs.
    var yours: [Habit] { habits.filter { $0.mineSince != nil } }
    var isGrowing: Bool { isUnderway && habit != nil && habit?.pausedAt == nil }

    /// The last answer to a question about the page itself.
    var lastAnswer: Said? { said.last { ![.habit, .month, .talk].contains($0.ask) } }

    /// A habit comes after a step that was tried.
    var canBecomeHabit: Bool { isUnderway && habit == nil && !step.isEmpty && lastAnswer?.ask == .how }

    func habitIsDue(_ now: Date = Date()) -> Bool {
        guard isGrowing, let day = habit?.askAt else { return false }
        return day <= now
    }

    /// The first day something here comes back.
    var nextDay: Date? { [askAt, isGrowing ? habit?.askAt : nil].compactMap { $0 }.min() }

    func beginHabit(moment: String, action: String, now: Date = Date(), calendar: Calendar = .current) {
        guard isUnderway, habit == nil else { return }
        let new = Habit(moment: moment, action: action, since: now, formSince: now,
                        askAt: calendar.date(byAdding: .day, value: daysToAsk(7), to: calendar.startOfDay(for: now)))
        habits.append(new)
        tell("A micro habit", new.words, now)
        // The step has become the habit.
        step = ""
        askAt = nil
        passes = 0
        pickedQuestion = ""
        pickedQuote = ""
    }

    /// Their answer to the question, and what follows from it.
    func answerHabit(_ ease: Habit.Ease, now: Date = Date(), calendar: Calendar = .current) -> Habit.Next {
        let before = habit?.easySince
        let isNew = (habit?.since ?? now) > (calendar.date(byAdding: .day, value: -28, to: now) ?? now)
        let days = switch ease {
        case .notReally: 7
        case .sometimes: isNew ? 7 : 14
        case .justHappens: 21
        }
        moveHabit(to: ease, now: now)
        let wait = daysToAsk(days)
        changeHabit { $0.askAt = calendar.date(byAdding: .day, value: wait, to: calendar.startOfDay(for: now)) }
        tell(Habit.question, ease.title, now)
        passes = 0
        // One question a visit, so a step that was due waits a week.
        if let day = askAt, day <= now { askAt = calendar.date(byAdding: .day, value: 7, to: calendar.startOfDay(for: now)) }
        switch ease {
        case .notReally: return .help
        case .sometimes: return .easier
        case .justHappens:
            if let before, before <= calendar.date(byAdding: .day, value: -14, to: now) ?? now { return .mine(since: before) }
            return .easier
        }
    }

    /// Moves the two circles, as theirs to set as a petal on the wheel.
    func moveHabit(to ease: Habit.Ease, now: Date = Date()) {
        changeHabit { habit in
            habit.ease = ease
            habit.easeOn = now
            if ease != .justHappens { habit.easySince = nil } else if habit.easySince == nil { habit.easySince = now }
        }
    }

    func tellWhatHelped(_ words: String, now: Date = Date()) { tell(Habit.easierQuestion, words, now) }

    /// A new form begins again: a week to try it, and the circles apart.
    func reshapeHabit(moment: String, action: String, as change: Habit.Change, now: Date = Date(), calendar: Calendar = .current) {
        guard let old = habit, old.moment != moment || old.action != action else { return }
        let wait = daysToAsk(7)
        changeHabit { habit in
            habit.moment = moment
            habit.action = action
            habit.formSince = now
            habit.askAt = calendar.date(byAdding: .day, value: wait, to: calendar.startOfDay(for: now))
            habit.ease = nil
            habit.easeOn = nil
            habit.easySince = nil
        }
        if let habit { tell(change.rawValue, habit.words, now) }
    }

    func keepHabitAsMine(now: Date = Date()) {
        guard let words = habit?.words else { return }
        changeHabit { $0.mineSince = now; $0.askAt = nil; $0.pausedAt = nil; $0.doneOn = nil }
        tell(Habit.yoursNow, words, now)
    }

    /// What was said about it stays on the page.
    func letHabitGo(now: Date = Date()) {
        guard let habit else { return }
        habits.removeAll { $0.id == habit.id }
        tell("Let go", habit.words, now)
    }

    /// With its page. It doesn't start again by itself, since another may be
    /// growing by then.
    func pauseHabit(now: Date = Date()) {
        guard habit?.pausedAt == nil else { return }
        changeHabit { $0.pausedAt = now; $0.doneOn = nil }
    }

    func resumeHabit(now: Date = Date(), calendar: Calendar = .current) {
        let wait = daysToAsk(7)
        changeHabit { habit in
            habit.pausedAt = nil
            habit.formSince = now
            habit.askAt = calendar.date(byAdding: .day, value: wait, to: calendar.startOfDay(for: now))
        }
    }

    func tapped(_ isDone: Bool, now: Date = Date()) { changeHabit { $0.doneOn = isDone ? now : nil } }

    func forgetOldTap(now: Date = Date(), calendar: Calendar = .current) {
        guard let habit, habit.doneOn != nil, !habit.isDone(on: now, calendar: calendar) else { return }
        changeHabit { $0.doneOn = nil }
    }

    /// A season's look back asks about its habit each week, so this question
    /// comes only every few weeks there.
    private func daysToAsk(_ usual: Int) -> Int { helpsRaw.isEmpty ? usual : 21 }

    private func changeHabit(_ change: (inout Habit) -> Void) {
        var all = habits
        guard let index = all.firstIndex(where: { $0.mineSince == nil }) else { return }
        change(&all[index])
        habits = all
    }

    private func tell(_ question: String, _ words: String, _ date: Date) {
        said.append(Said(date: date, ask: .habit, question: question, text: words))
    }
}
