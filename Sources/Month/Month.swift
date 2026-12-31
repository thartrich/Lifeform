import Foundation

/// A guided month under way. It holds only where someone is. What they say
/// goes on a page of its own, so it stays when the month ends or is left.
///
/// Nothing here has a date to meet. A part ends when they're done with it.
struct Month: Codable, Equatable {
    var startedAt: Date
    var path: MonthPath
    var pace: MonthPace
    /// Begun in the first setup, so it's called their first.
    var isFirst: Bool
    /// What they said first, which may be nothing.
    var words = ""
    /// The part of life it's about, once that's known.
    var area: String?
    /// The page for what they say. Empty until there's something to keep.
    var pageKey = ""
    var part = MonthPart.notice
    /// Questions they've answered, word for word, so none is asked twice.
    var asked: [String] = []
    /// Moves along when they'd like another question.
    var turn = 0
    /// The day the questions are counted from.
    var turnSince: Date
    /// The question that follows best from the last answer, and the words of
    /// theirs it follows from. Empty when Apple Intelligence didn't pick.
    var picked = ""
    var quote = ""
    /// When they last answered one. The next can wait a day.
    var answeredAt: Date?
    /// They were asked whether to turn to another part of life.
    var settledArea = false
    /// The principle that goes with this. Empty until there is one.
    var principleID = ""
    /// They kept, or passed over, the season they already had.
    var settledSeason = false
    /// The last time they did something here.
    var touchedAt: Date
    /// How it was before, to go back to.
    var rhythmBefore: String
    var frequencyBefore: String

    // MARK: The question to carry

    /// What's left to ask in this part.
    func questions(hasTried: Bool) -> [String] {
        let mine = MonthWords.questions(for: path)
        let own: [String] = switch part {
        case .notice: mine.notice
        case .choose: mine.choose
        case .attempt: hasTried ? mine.afterStep : mine.beforeStep
        case .keep: mine.keep
        }
        let left = (own + [MonthWords.forEveryone(part)]).filter { !asked.contains($0) }
        guard left.contains(picked) else { return left }
        return [picked] + left.filter { $0 != picked }
    }

    /// The one for a day, or a week at a weekly pace. nil once all are
    /// answered. An unanswered one simply gives way to the next.
    func question(on date: Date, hasTried: Bool, calendar: Calendar = .current) -> String? {
        let left = questions(hasTried: hasTried)
        guard !left.isEmpty else { return nil }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: turnSince), to: calendar.startOfDay(for: date)).day ?? 0
        let moved = max(0, pace == .weekly ? days / 7 : days)
        return left[(turn + moved) % left.count]
    }

    /// Their own words, when this question follows from them.
    func quote(for question: String) -> String? { question == picked && !quote.isEmpty ? quote : nil }

    // MARK: What there is to do

    enum Sitting: Equatable {
        /// Where I stand, then the area's own activity.
        case activity
        /// Which part of life it's about.
        case whichArea
        /// Another part of life is further away. Stay, or turn to it?
        case turn(String)
        case principle
        case step
        /// How the step went.
        case tried
        case season
        /// This part is done.
        case done
    }

    /// What's already there, whether it was made for the month or before.
    struct Facts {
        var hasStood = false
        var hasDoneActivity = false
        /// The part of life furthest away, when it's another than the month's.
        var furthest: String?
        var hasStep = false
        var hasTried = false
        var hasSeason = false
    }

    func sitting(_ facts: Facts) -> Sitting {
        switch part {
        case .notice:
            if !facts.hasStood { return .activity }
            if area == nil { return .whichArea }
            if !settledArea, let other = facts.furthest { return .turn(other) }
            return .done
        case .choose:
            if area == nil { return .whichArea }
            if !facts.hasDoneActivity { return .activity }
            return principleID.isEmpty ? .principle : .done
        case .attempt:
            if !facts.hasStep { return .step }
            return facts.hasTried ? .done : .tried
        case .keep:
            return facts.hasSeason ? .done : .season
        }
    }

    // MARK: Moving

    mutating func answered(_ question: String, now: Date, calendar: Calendar = .current) {
        if !asked.contains(question) { asked.append(question) }
        picked = ""
        quote = ""
        turn = 0
        answeredAt = now
        // The next one is for tomorrow, or next week.
        turnSince = calendar.date(byAdding: .day, value: pace == .weekly ? 7 : 1, to: calendar.startOfDay(for: now)) ?? now
        touchedAt = now
    }

    /// They've answered the one for today, or this week.
    func isResting(_ now: Date, calendar: Calendar = .current) -> Bool {
        guard answeredAt != nil else { return false }
        return now < calendar.startOfDay(for: turnSince)
    }

    /// On to the next part, finished with this one or not.
    mutating func goOn(now: Date) {
        guard let next = part.next else { return }
        part = next
        picked = ""
        quote = ""
        answeredAt = nil
        turn = 0
        turnSince = now
        touchedAt = now
    }

    /// Long enough that they're welcomed back first.
    func hasBeenAway(_ now: Date) -> Bool {
        now.timeIntervalSince(touchedAt) > (pace == .weekly ? 16 : 8) * 86_400
    }

    /// Reminders ease off after the first part. They never go up again.
    static func eased(_ frequency: Frequency, pace: MonthPace, leaving part: MonthPart) -> Frequency {
        part == .notice && pace == .days && frequency == .rhythm ? .daily : frequency
    }

    /// The part of life that's furthest from where they want it, unless the
    /// month's own is about as far.
    static func furthest(in placed: [(area: String, closeness: Double)], besides area: String?) -> String? {
        guard let area, let far = placed.min(by: { $0.closeness < $1.closeness }), far.area != area else { return nil }
        guard let own = placed.first(where: { $0.area == area }) else { return far.area }
        return own.closeness - far.closeness > 0.05 ? far.area : nil
    }
}

/// What Apple Intelligence makes of someone's first words. It picks from the
/// ways to start and the parts of life there are, and never writes anything.
struct MonthReading: Equatable {
    var path: MonthPath
    var area: String?
    /// The words of theirs the next question follows from.
    var quote: String?

    static func prompt(_ said: String, areas: [String]) -> String {
        """
        They were asked what they'd like to be different a month from now.
        Text: \(said)

        Kinds:
        missing = something they want more of, or want back, such as time, rest or people
        much = something takes too much from them, and they want less of it
        begin = something new they want to start, learn or become
        unsure = it doesn't say what they want

        Examples:
        "I'd like to see my friends again" is missing
        "I never stop answering messages" is much
        "I want to learn to swim" is begin
        "I don't know, something" is unsure

        Parts of life: \(areas.joined(separator: ", "))

        Choose a part of life only when words in the text clearly point to it. Answer in four lines:
        kind: missing or much or begin or unsure
        area: a part of life from the list, or none
        clue: the words in the text that point to that part of life, copied exactly, or none
        words: two to six words in the text that matter most, copied exactly
        """
    }

    /// nil when it doesn't name one of the kinds.
    static func read(_ reply: String, of words: String, areas: [Guess.Option]) -> MonthReading? {
        guard let kind = value(of: "kind", in: reply)?.lowercased() else { return nil }
        let kinds: [(String, MonthPath)] = [("missing", .missing), ("much", .tooMuch), ("begin", .beginning), ("unsure", .unsure)]
        let named = kinds.filter { kind.contains($0.0) }
        guard named.count == 1, let path = named.first?.1 else { return nil }
        let clue = value(of: "clue", in: reply).flatMap { NextQuestion.phrase($0, in: words, atLeast: 2) }
        let isPointed = clue.map { !Feeling.pointsNowhere($0) } ?? false
        return MonthReading(path: path,
                            area: isPointed ? value(of: "area", in: reply).flatMap { Guess.pick($0, from: areas) } : nil,
                            quote: value(of: "words", in: reply).flatMap { NextQuestion.phrase($0, in: words) })
    }

    private static func value(of key: String, in reply: String) -> String? {
        for line in reply.split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: ":", maxSplits: 1)
            guard parts.count == 2,
                  parts[0].lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " \t*_-•")) == key else { continue }
            return String(parts[1])
        }
        return nil
    }
}

/// The opening, while it's being answered.
struct MonthDraft {
    enum Answer: Equatable { case yes(MonthPace), notNow }

    var words = ""
    /// Read by Apple Intelligence, or tapped. nil until one of them has.
    var path: MonthPath?
    var area: String?
    var quote: String?
    /// The words that were read, so they aren't read twice.
    var readWords: String?
    /// Apple Intelligence found their path, so its first question is asked.
    var isRead = false
    var reply = ""
    /// Nothing is chosen for them.
    var answer: Answer?
    var reminds = true

    private var said: String { words.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The way to start, with nothing known.
    var start: MonthPath { said.isEmpty ? .unsure : path ?? .unsure }

    /// The second question, or nil when they pick from four plain answers.
    var question: String? { said.isEmpty || isRead ? MonthWords.questions(for: start).notice.first : nil }

    /// Their words before the question. Long ones aren't cut short.
    var quoted: String? {
        if let quote { return quote }
        let plain = said.trimmingCharacters(in: CharacterSet(charactersIn: ".… "))
        return plain.isEmpty || plain.count > 90 ? nil : plain
    }

    /// What the second question follows from. Not being sure isn't quoted back.
    var lead: String? { start == .unsure && question != nil ? nil : quoted }

    /// New words are read afresh, and what they've answered stays.
    mutating func wordsChanged() {
        guard readWords != said else { return }
        isRead = false
        path = nil
        area = nil
        quote = nil
        readWords = nil
    }

    mutating func take(_ reading: MonthReading?, for words: String) {
        readWords = words
        guard let reading else { return }
        isRead = true
        path = reading.path
        area = reading.area
        quote = reading.quote
    }

    var hasSaidSomething: Bool { !said.isEmpty || !reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    func month(isFirst: Bool, pageKey: String, rhythm: Rhythm, frequency: Frequency, now: Date) -> Month? {
        guard case .yes(let pace) = answer else { return nil }
        var month = Month(startedAt: now, path: start, pace: pace, isFirst: isFirst, words: said, area: area, pageKey: pageKey,
                          turnSince: now, touchedAt: now, rhythmBefore: rhythm.rawValue, frequencyBefore: frequency.rawValue)
        if let question, !reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { month.asked = [question] }
        return month
    }
}
