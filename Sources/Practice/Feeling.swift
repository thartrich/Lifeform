import Foundation

/// Notices when someone says how they feel rather than what they want, so the
/// first question meets the feeling. It's a plain list of words, read on this
/// device. It never names a feeling they didn't.
enum Feeling {
    /// Each feeling, and the question that follows from it. Reword them here.
    private static let openings: [(words: Set<String>, question: String)] = [
        (["stuck", "blocked", "trapped"], "What feels stuck?"),
        (["lost", "confused", "unsure", "uncertain", "torn"], "What feels unclear?"),
        (["overwhelmed", "swamped", "overloaded"], "What feels like too much?"),
        (["tired", "exhausted", "drained", "burned", "burnt", "worn", "depleted"], "What's been taking your energy?"),
        (["anxious", "worried", "nervous", "stressed", "scared", "afraid", "uneasy"], "What's on your mind the most?"),
        (["lonely", "alone", "isolated", "disconnected"], "Who or what do you miss?"),
        (["angry", "frustrated", "annoyed", "irritated", "resentful"], "What got to you?"),
        (["sad", "down", "low", "heavy", "hurt", "discouraged", "defeated"], "What feels heavy right now?"),
        (["unmotivated", "bored", "restless", "numb", "empty", "flat"], "What's missing right now?"),
        (good, "What brought that on?"),
    ]
    private static let good: Set<String> = ["excited", "happy", "proud", "grateful", "hopeful", "calm", "inspired", "energized"]
    private static let all = openings.reduce(into: Set<String>()) { $0.formUnion($1.words) }

    /// Asked when no feeling above is named, and after the one that is.
    private static let general = ["What's behind that feeling?", "Where do you notice it most?", "When did it start?"]

    /// Words that say nothing about which part of life it is.
    private static let filler: Set<String> = [
        "i", "i'm", "im", "i've", "ive", "am", "is", "it", "it's", "its", "a", "an", "the", "and", "or", "but", "of", "to", "in", "on",
        "at", "for", "with", "about", "be", "been", "have", "had", "has", "was", "me", "my", "myself", "this", "that", "feel", "feels",
        "feeling", "felt", "so", "really", "very", "just", "bit", "little", "lot", "too", "quite", "pretty", "kind", "kinda", "sort",
        "still", "again", "today", "tonight", "lately", "now", "right", "week", "always", "all", "out", "everything", "nothing",
        "something", "things", "life", "super", "totally", "completely", "not", "no", "don't", "know", "why", "how", "what",
    ]
    private static let wants: Set<String> = ["want", "wanna", "i'd", "would", "need", "goal", "goals", "let's", "lets", "start", "stop", "learn", "try"]
    /// These say something else as often as a feeling: "I'm down to one client".
    private static let loose: Set<String> = ["down", "low", "flat", "empty", "heavy", "alone", "hurt", "burned", "burnt", "worn", "blocked"]
    private static let negations: Set<String> = ["not", "no", "never", "don't", "isn't", "wasn't", "less", "longer"]

    /// The questions to open with, the closest first.
    static func questions(for words: String) -> [String] {
        let said = tokens(words)
        guard let at = named(in: said), let opening = openings.first(where: { $0.words.contains(said[at]) }) else { return general }
        return [opening.question] + general
    }

    /// True when the feeling is the point: "feeling stuck!", "I'm so tired".
    static func isMain(in words: String) -> Bool {
        let said = tokens(words)
        guard said.count <= 14, !said.contains(where: wants.contains), let at = named(in: said) else { return false }
        let before = said[max(0, at - 4)..<at]
        if before.contains(where: ["feel", "feels", "feeling", "felt"].contains) { return true }
        if !loose.contains(said[at]), before.contains(where: ["i'm", "im", "am"].contains) { return true }
        return pointsNowhere(words)
    }

    /// The first feeling they name and don't take back, as in "not worried".
    private static func named(in said: [String]) -> Int? {
        var from = 0
        for index in said.indices where all.contains(said[index]) {
            if !said[max(from, index - 3)..<index].contains(where: negations.contains) { return index }
            // "Not" belongs to that one, so the next is read afresh.
            from = index + 1
        }
        return nil
    }

    /// A good feeling can simply be kept.
    static func isGood(_ words: String) -> Bool {
        !tokens(words).contains { all.subtracting(good).contains($0) }
    }

    /// Names something good, with nothing hard beside it. When it can't tell,
    /// it says no.
    static func namesGood(_ words: String) -> Bool {
        let said = tokens(words)
        guard !said.contains(where: all.subtracting(good).union(hard).contains) else { return false }
        return said.indices.contains { index in
            good.union(lighter).contains(said[index]) && !said[max(0, index - 3)..<index].contains(where: negations.contains)
        }
    }
    private static let lighter: Set<String> = ["better", "good", "great", "light", "lighter", "strong", "stronger", "clear", "clearer", "rested",
                                               "alive", "steady", "peaceful", "content", "relaxed", "awake", "easy", "easier", "free", "confident", "energetic"]
    private static let hard: Set<String> = ["bad", "awful", "terrible", "worse", "hard", "guilty", "ashamed", "hopeless", "sore", "sick", "pain", "slow"]

    /// Names something hard and doesn't take it back.
    static func saysHard(_ words: String) -> Bool {
        let said = tokens(words)
        return said.indices.contains { index in
            let word = said[index], before = said[max(0, index - 3)..<index]
            guard all.subtracting(good).union(hard).contains(word), !before.contains(where: negations.contains) else { return false }
            if ["hard", "slow"].contains(word) { return !before.contains { ["work", "worked", "working", "going", "took"].contains($0) } && word == "hard" }
            // "Down to one client" isn't a feeling. "Feeling down" is.
            return !loose.contains(word) || before.contains { ["feel", "feels", "feeling", "felt", "i'm", "im", "so"].contains($0) }
        }
    }

    /// Something they want, or want to change.
    static func saysWant(_ words: String) -> Bool {
        let said = tokens(words)
        return said.indices.contains { index in
            guard wants.union(["wish", "resolution", "hoping"]).contains(said[index]) else { return false }
            return !said[max(0, index - 2)..<index].contains(where: negations.contains)
        }
    }

    /// Nothing here but a feeling, so no part of life can be read from it.
    static func pointsNowhere(_ words: String) -> Bool {
        tokens(words).allSatisfy { all.contains($0) || filler.contains($0) }
    }

    private static func tokens(_ text: String) -> [String] {
        text.lowercased().replacingOccurrences(of: "’", with: "'")
            .split { !($0.isLetter || $0.isNumber || $0 == "'") }.map(String.init)
    }
}
