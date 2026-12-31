import Foundation

/// How a season runs: what they live by, a declaration, a mindset, one tiny
/// habit, and how it feels as they move through it. Every part can be empty,
/// and everything after it still works.

/// How someone felt, in their own words. It says when they said it and nothing
/// about what they did that day.
struct Felt: Codable, Hashable, Identifiable {
    /// The raw names are saved, so they never change.
    enum Kind: String, Codable {
        /// A few words, any time.
        case word
        /// Where there was a little of the declaration, from a week's look back.
        case little
    }

    var id = UUID()
    var date: Date
    var words: String
    var kind = Kind.word
}

/// What a declaration or a mindset used to say.
struct Reworded: Codable, Hashable {
    enum Kind: String, Codable { case declaration, mindset }

    var date: Date
    var kind: Kind
    var words: String
}

extension Season {
    // MARK: Where it lives

    /// The one they're in. Only one is open at a time.
    var isOpen: Bool { endedAt == nil && restingSince == nil }
    var isResting: Bool { endedAt == nil && restingSince != nil }

    /// The part of life it's for. Older seasons may lean on several, and the
    /// first is home.
    var home: String? { areas.first }

    // MARK: What it lives out

    /// None, one or two of what they live by.
    var principleIDs: [String] {
        get { [servesPrincipleID, alsoServesPrincipleID].filter { !$0.isEmpty } }
        set {
            servesPrincipleID = newValue.first ?? ""
            alsoServesPrincipleID = newValue.count > 1 ? newValue[1] : ""
        }
    }

    // MARK: Saying it differently

    /// Keeps what it said before, unless that was only said today.
    func say(_ kind: Reworded.Kind, _ words: String, now: Date = Date(), calendar: Calendar = .current) {
        let new = words.trimmed
        let old = kind == .declaration ? lookingOutFor : mindset
        guard new != old else { return }
        let since = reworded.last { $0.kind == kind }?.date ?? startedAt
        if !old.trimmed.isEmpty, !calendar.isDate(since, inSameDayAs: now) {
            reworded.append(Reworded(date: now, kind: kind, words: old))
        }
        if kind == .declaration { lookingOutFor = new } else { mindset = new }
    }

    // MARK: How it feels

    func feel(_ words: String, _ kind: Felt.Kind = .word, now: Date = Date()) {
        let words = words.trimmed
        guard !words.isEmpty else { return }
        felt.append(Felt(date: now, words: words, kind: kind))
    }

    /// Words they've used before, the latest first. Only short ones fit a chip.
    func ownFeelings(_ limit: Int = 5) -> [String] {
        var seen: Set<String> = []
        var found: [String] = []
        for each in felt.reversed() where each.kind == .word && each.words.count <= 24 {
            guard seen.insert(each.words.lowercased()).inserted else { continue }
            found.append(each.words)
            if found.count == limit { break }
        }
        return found
    }

    /// Something they said on an earlier day, to see beside a good word. A hard
    /// day is never held up against another.
    func earlierFeeling(beside words: String, now: Date = Date(), calendar: Calendar = .current) -> Felt? {
        guard Feeling.namesGood(words) else { return nil }
        let today = calendar.startOfDay(for: now)
        return felt.first { $0.kind == .word && $0.date < today && $0.words.lowercased() != words.trimmed.lowercased() }
    }

    /// Weeks with something said in them, the newest first.
    func feltWeeks(calendar: Calendar = .current) -> [FeltWeek] {
        Dictionary(grouping: felt) { calendar.dateInterval(of: .weekOfYear, for: $0.date)?.start ?? calendar.startOfDay(for: $0.date) }
            .map { FeltWeek(season: self, start: $0.key, felt: $0.value.sorted { $0.date < $1.date }) }
            .sorted { $0.start > $1.start }
    }

    // MARK: The week's look back

    /// Said since the last look back, and no longer ago than a week.
    func feltLately(now: Date = Date(), calendar: Calendar = .current) -> [Felt] {
        let week = calendar.date(byAdding: .day, value: -7, to: calendar.startOfDay(for: now)) ?? now
        return felt.filter { $0.date >= max(week, lookedBackAt ?? .distantPast) && $0.date <= now }
    }

    /// It waits on Today from the day they look back, for a few days. After
    /// that the week has gone by, and nothing is said about it.
    func isLookBackDue(on weekday: Int, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard isOpen, !lookingOutFor.isEmpty || !mindset.isEmpty || !felt.isEmpty else { return false }
        let today = calendar.startOfDay(for: now)
        let back = (calendar.component(.weekday, from: today) - weekday + 7) % 7
        guard back < 4, let day = calendar.date(byAdding: .day, value: -back, to: today) else { return false }
        // There's a little to look back on first.
        guard let ready = calendar.date(byAdding: .day, value: 3, to: calendar.startOfDay(for: startedAt)), day >= ready else { return false }
        if let lookedBackAt, lookedBackAt >= day { return false }
        if let lookBackPassedOn, calendar.isDate(lookBackPassedOn, inSameDayAs: now) { return false }
        return true
    }
}

/// A week of how a season felt, as one line of Look back.
struct FeltWeek: Hashable {
    let season: Season
    let start: Date
    let felt: [Felt]

    /// The day of the last thing said.
    var date: Date { felt.last?.date ?? start }
    var words: String { felt.map(\.words).joined(separator: ", ") }

    static func == (one: FeltWeek, other: FeltWeek) -> Bool { one.season === other.season && one.start == other.start && one.felt == other.felt }
    func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(season))
        hasher.combine(start)
    }
}

/// How long a season might last: a few months, up to a year. It's kept as a
/// plain month, and any other words of theirs do as well.
enum SeasonLength: Int, CaseIterable, Identifiable {
    case three = 3, six = 6, year = 12

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .three: "About three months"
        case .six: "About six months"
        case .year: "About a year"
        }
    }

    /// The month it might end in, with the year when that's another one.
    func end(from start: Date, calendar: Calendar = .current) -> String {
        // Three months from January 1 is through March.
        let last = calendar.date(byAdding: .day, value: -1, to: calendar.date(byAdding: .month, value: rawValue, to: start) ?? start) ?? start
        let isSameYear = calendar.isDate(last, equalTo: start, toGranularity: .year)
        return isSameYear ? last.formatted(.dateTime.month(.wide)) : last.formatted(.dateTime.month(.wide).year())
    }
}

extension SeasonHelp {
    /// The page the season's habit grows on: one that helps with it, or the
    /// commitment's own.
    static func habit(of season: Season, in notes: [Note]) -> Note? {
        guard let growing = Habit.growing(in: notes) else { return nil }
        return growing.helps(season) || (!season.pageKey.isEmpty && growing.key == season.pageKey) ? growing : nil
    }
}

/// Something of their own they keep coming back to. It's found by the words
/// two sentences share, so it's always a sentence they wrote.
enum LivedLine {
    struct Said {
        let words: String
        let date: Date
    }

    /// What they said in a season: how it felt, notes, answers and practices.
    static func said(in season: Season, notes: [Note], entries: [Entry], calendar: Calendar = .current) -> [Said] {
        let start = calendar.startOfDay(for: season.startedAt), end = season.endedAt ?? .distantFuture
        var all = season.felt.map { Said(words: $0.words, date: $0.date) }
        for note in notes where note.jointKey.isEmpty && !note.isFromSeason {
            all.append(Said(words: note.text, date: note.createdAt))
            all += note.said.filter { $0.ask != .habit }.map { Said(words: $0.text, date: $0.date) }
        }
        for entry in entries {
            all += (entry.answers.map(\.text) + [entry.intention, entry.gave]).map { Said(words: $0, date: entry.date) }
        }
        return all.filter { $0.date >= start && $0.date <= end }.flatMap(sentences)
    }

    /// Up to five, the one they came back to most first. It takes three
    /// different days, so a single long evening isn't a pattern.
    static func candidates(from said: [Said], besides known: [String], calendar: Calendar = .current) -> [String] {
        let own = said.filter { (3...16).contains($0.words.split(separator: " ").count) && $0.words.count <= 110 && !$0.words.hasSuffix("?") && !Care.isNeeded(for: $0.words) }
        var found: [(words: String, days: Int)] = []
        for one in own.reversed() {
            let days = Set(said.filter { MilestoneDraft.shared(one.words, $0.words) >= 2 }.map { calendar.startOfDay(for: $0.date) })
            guard days.count >= 3 else { continue }
            guard !(known + found.map(\.words)).contains(where: { MilestoneDraft.shared($0, one.words) >= 2 || $0.lowercased() == one.words.lowercased() }) else { continue }
            found.append((one.words, days.count))
        }
        return Array(found.sorted { $0.days > $1.days }.map(\.words).prefix(5))
    }

    /// One by one, each with the mark it ends in.
    static func sentences(_ said: Said) -> [Said] {
        var all: [Said] = []
        var current = ""
        func close() {
            let words = current.trimmed
            if !words.isEmpty { all.append(Said(words: words, date: said.date)) }
            current = ""
        }
        let characters = Array(said.words)
        for (index, character) in characters.enumerated() {
            if character.isNewline { close(); continue }
            current.append(character)
            let isLast = index + 1 == characters.count || characters[index + 1].isWhitespace
            if ".!?".contains(character), isLast { close() }
        }
        close()
        return all
    }
}
