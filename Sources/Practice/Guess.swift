import Foundation

/// Where someone's words may belong: a place and, when it's clear, the part of
/// life or the activity. It's only ever a suggestion.
struct Guess: Equatable {
    var place: Place
    var area: String?
    var activityID: String?

    /// A name the model can answer with, and what it stands for here.
    struct Option {
        let id: String
        let name: String
    }

    /// Reads the model's three short lines. nil when they don't name a place
    /// that's on offer, so the person chooses instead.
    static func read(_ reply: String, places: [Place], areas: [Option], activities: [Option]) -> Guess? {
        guard let named = value(of: "place", in: reply),
              let place = places.first(where: { same($0.keyword, named) }) else { return nil }
        let area = value(of: "area", in: reply).flatMap { find($0, in: areas) }
        let activity = value(of: "activity", in: reply).flatMap { find($0, in: activities) }
        return Guess(place: place,
                     area: place == .note || place == .line ? area : nil,
                     activityID: place == .activity ? activity : nil)
    }

    private static func value(of key: String, in reply: String) -> String? {
        for line in reply.split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: ":", maxSplits: 1)
            guard parts.count == 2, same(String(parts[0]), key) else { continue }
            return String(parts[1])
        }
        return nil
    }

    private static func find(_ name: String, in options: [Option]) -> String? {
        options.first { same($0.name, name) }?.id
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

extension Place {
    /// The one word the model answers with.
    var keyword: String {
        switch self {
        case .note: "note"
        case .line: "line"
        case .form: "change"
        case .activity: "activity"
        }
    }

    /// Finishes "Looks like ___."
    func looksLike(area: String?, activity: String?) -> String {
        switch self {
        case .note: area.map { "a note about \($0)" } ?? "a note"
        case .line: area.map { "a line for \($0)" } ?? "a line for a part of your life"
        case .form: "a change to your commitment"
        case .activity: activity.map { "something for \($0)" } ?? "something to work through"
        }
    }
}
