import Foundation

/// Where someone's words may belong: a place and, when it's clear, the part of
/// life or the activity. It's only ever a suggestion.
struct Guess: Equatable {
    var place: Place
    var area: String?
    var activityID: String?
    /// Clear enough to go there without asking. It can still be changed.
    var isClear = false
    /// It says how they feel more than what they want.
    var isFeeling = false

    /// A name the model can answer with, and what it stands for here.
    struct Option {
        let id: String
        let name: String
    }

    /// Reads the model's short lines. nil when they don't name a place that's
    /// on offer.
    ///
    /// A part of life only counts with a clue: words of theirs that point to it
    /// and say more than how they feel. Without one the area stays open.
    static func read(_ reply: String, of words: String, places: [Place], areas: [Option]) -> Guess? {
        // Without a "place" line, only the first line counts: a longer answer
        // may use the same words to say something else.
        let first = reply.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        let said = value(of: "place", in: reply) ?? (first.count <= 40 ? first : "")
        guard let word = tokens(said).first(where: { word in word == feeling || places.contains { $0.keyword == word } }),
              let place = word == feeling ? .page : places.first(where: { $0.keyword == word }) else { return nil }
        let clue = value(of: "clue", in: reply).flatMap { NextQuestion.phrase($0, in: words, atLeast: 2) }
        let area = value(of: "area", in: reply).flatMap { pick($0, from: areas) }
        let isPointed = clue.map { !Feeling.pointsNowhere($0) } ?? false
        return Guess(place: place, area: isPointed && [.page, .note, .milestone, .line].contains(place) ? area : nil, isFeeling: word == feeling)
    }

    /// The word the model answers with for a feeling, which gets a page.
    static let feeling = "feeling"

    /// The option an answer names: exactly, or as whole words in a few more.
    static func pick(_ reply: String, from options: [Option]) -> String? {
        if let exact = options.first(where: { same($0.name, reply) }) { return exact.id }
        guard reply.count <= 80 else { return nil }
        let said = " " + tokens(reply).joined(separator: " ") + " "
        let named = options.filter { option in
            let name = tokens(option.name).joined(separator: " ")
            return !name.isEmpty && said.contains(" " + name + " ")
        }
        // The longest, so "Social work" isn't read as "Social".
        return named.max { $0.name.count < $1.name.count }?.id
    }

    private static func tokens(_ text: String) -> [String] {
        text.lowercased().replacingOccurrences(of: "’", with: "'")
            .split { !($0.isLetter || $0.isNumber || $0 == "'") }.map(String.init)
    }

    private static func value(of key: String, in reply: String) -> String? {
        for line in reply.split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: ":", maxSplits: 1)
            guard parts.count == 2, same(String(parts[0]), key) else { continue }
            return String(parts[1])
        }
        return nil
    }

    /// Ignores case and the marks a model likes to add around a word.
    private static func same(_ one: String, _ other: String) -> Bool {
        plain(one) == plain(other)
    }

    private static func plain(_ text: String) -> String {
        text.lowercased()
            .replacingOccurrences(of: "’", with: "'")
            .trimmingCharacters(in: CharacterSet(charactersIn: " \t*_-•.\"“”`[]<>"))
    }
}

/// Why there's no guess. Each is said differently, so a test shows which one
/// it was.
struct Miss: Error, Equatable {
    enum Reason: String {
        case declined, busy, notReady, language, tooLong, unreadable, failed
    }

    let reason: Reason
    /// The system's own words, to look at when something needs fixing.
    let detail: String

    var message: String {
        switch reason {
        case .declined: "Apple Intelligence declined to read this one, so it's yours to choose."
        case .busy: "Apple Intelligence is busy right now. Try again in a moment, or choose yourself."
        case .notReady: "Apple Intelligence isn't loaded on this device yet. Try again later, or choose yourself."
        case .language: "Apple Intelligence doesn't support this language, so it's yours to choose."
        case .tooLong: "This is longer than Apple Intelligence can read at once, so it's yours to choose."
        case .unreadable: "Apple Intelligence answered, but not with a place Lifeform knows. It's yours to choose."
        case .failed: "Apple Intelligence ran into an error, so it's yours to choose."
        }
    }

    /// Sorts an error by its name. The type changed between system versions
    /// and the names didn't.
    init(_ error: any Error) {
        let name = String(describing: error)
        let system = error as NSError
        let kinds: [(String, Reason)] = [
            ("guardrail", .declined), ("refusal", .declined), ("ratelimit", .busy), ("concurrent", .busy),
            ("assets", .notReady), ("unsupportedlanguage", .language), ("contextwindow", .tooLong), ("contextsize", .tooLong),
        ]
        let plain = name.lowercased()
        reason = kinds.first { plain.contains($0.0) }?.1 ?? .failed
        detail = "\(type(of: error)) \(system.code): \(name.prefix(300))"
    }

    init(unreadable reply: String) {
        reason = .unreadable
        detail = "It answered: \(reply.prefix(300))"
    }
}

extension Place {
    /// The one word the model answers with.
    var keyword: String {
        switch self {
        case .page: "keep"
        case .note: "note"
        case .milestone: "milestone"
        case .line: "line"
        case .form: "change"
        case .activity: "activity"
        }
    }

    /// Finishes "Looks like ___."
    func looksLike(area: String?, activity: String?) -> String {
        switch self {
        case .page: area.map { "something to keep going with, on \($0)" } ?? "something to keep going with"
        case .note: area.map { "a note about \($0)" } ?? "a note"
        case .milestone: "a moment worth marking"
        case .line: area.map { "a line for \($0)" } ?? "a line for a part of your life"
        case .form: "a change to your commitment"
        case .activity: activity.map { "something for \($0)" } ?? "something to work through"
        }
    }
}
