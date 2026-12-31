import Foundation

/// A milestone is a moment worth marking, in the person's own words. It's a
/// note with a day of its own, so it lives in the Log like everything else.
/// Nothing leads up to it: no date to meet, no progress and no total.
extension Note {
    var isMilestone: Bool { milestoneOn != nil }

    /// The day it belongs to in the Log.
    var day: Date { milestoneOn ?? createdAt }

    /// What they first said they'd like, to see beside the moment.
    var firstWish: (words: String, date: Date) {
        said.first { $0.ask == .want }.map { ($0.text, $0.date) } ?? (text, createdAt)
    }

    /// Back to a plain note, with the same words.
    func stopBeingMilestone() {
        milestoneOn = nil
        milestoneOf = ""
        madePossible = ""
        milestoneSeason = ""
    }
}

/// What someone is writing before it's marked.
struct MilestoneDraft: Equatable {
    var words = ""
    var day = Date()
    /// The page it came from, or empty.
    var pageKey = ""
    /// It's the moment that page was looking out for.
    var isTheOne = false
    var made = ""
    /// Used when there's no page to take them from.
    var areas: [String] = []

    /// From words said on Today. A page that shares them is filled in, and
    /// can be changed before anything is kept.
    init(words: String, areas: [String] = [], pages: [Note] = []) {
        self.words = words
        self.areas = areas
        guard let page = Self.page(for: words, in: pages) else { return }
        pageKey = page.key
        isTheOne = Self.shared(words, page.lookingOutFor) >= 2
    }

    /// From a page, with the moment it was looking out for when it happened.
    init(page: Note, happened: Bool = false) {
        words = happened ? page.lookingOutFor : ""
        pageKey = page.key
        isTheOne = happened
        areas = page.areas
    }

    /// A season's, now that it's here.
    init(season: Season) {
        words = season.lookingOutFor
        areas = season.areas
    }

    /// One that's already marked.
    init(_ milestone: Note) {
        words = milestone.text
        day = milestone.day
        pageKey = milestone.milestoneOf
        made = milestone.madePossible
        areas = milestone.areas
    }

    func apply(to note: Note, pages: [Note], now: Date = Date()) {
        let page = pageKey.isEmpty ? nil : pages.first { $0.key == pageKey }
        let isNewPage = note.milestoneOf != pageKey
        note.text = words.trimmingCharacters(in: .whitespacesAndNewlines)
        if note.keptAt == nil { note.keptAt = now }
        note.milestoneOn = day
        note.milestoneOf = pageKey
        note.madePossible = made.trimmingCharacters(in: .whitespacesAndNewlines)
        note.areas = isNewPage && !(page?.areas ?? []).isEmpty ? page?.areas ?? [] : areas
        if isTheOne { page?.lookingOutFor = "" }
    }

    // MARK: Which page

    /// The page that shares the most words, when it's at least two.
    static func page(for words: String, in pages: [Note]) -> Note? {
        let found = pages.map { page in
            (page, max(shared(words, page.lookingOutFor), shared(words, page.text), shared(words, page.firstWish.words)))
        }
        return found.filter { $0.1 >= 2 }.max { $0.1 < $1.1 }?.0
    }

    /// How many telling words two sentences share. "Hiked" meets "hike".
    static func shared(_ one: String, _ other: String) -> Int {
        let others = stems(other)
        return stems(one).filter { others.contains($0) }.count
    }

    private static let common: Set<String> = ["with", "that", "this", "have", "from", "like", "want", "been", "were", "what", "when", "then",
                                              "able", "just", "some", "more", "about", "would", "could", "really", "today", "feel", "felt",
                                              "being", "the", "and", "was", "are", "for", "you", "had", "has", "not", "one", "all", "day", "days", "out", "but", "get", "got", "did", "can",
                                              "how", "why", "who", "our", "its", "his", "her", "him", "she", "too", "now", "new", "way", "may", "any", "own", "long", "good",
                                              "even", "ever", "very", "much", "only", "than", "over", "will", "well", "don", "wasn", "didn", "couldn", "there", "they", "them", "into", "time", "first", "without", "again", "make", "made"]

    private static func stems(_ text: String) -> Set<String> {
        let words = text.lowercased().split { !$0.isLetter }.map(String.init).filter { $0.count >= 3 && !common.contains($0) }
        return Set(words.map { String($0.prefix(4)) })
    }
}

/// What a season holds when it closes: moments they marked and habits that
/// became theirs. It never says what didn't happen.
enum SeasonStory {
    static func milestones(of season: Season, in notes: [Note], calendar: Calendar = .current) -> [Note] {
        notes.filter { $0.isMilestone && (holds($0.day, season, calendar) || $0.isMilestone(of: season)) }.sorted { $0.day > $1.day }
    }

    static func yours(of season: Season, in notes: [Note], calendar: Calendar = .current) -> [Habit] {
        notes.flatMap(\.yours).filter { habit in habit.mineSince.map { holds($0, season, calendar) } ?? false }
            .sorted { ($0.mineSince ?? .distantPast) > ($1.mineSince ?? .distantPast) }
    }

    private static func holds(_ date: Date, _ season: Season, _ calendar: Calendar) -> Bool {
        date >= calendar.startOfDay(for: season.startedAt) && date <= season.endedAt ?? .distantFuture
    }
}
