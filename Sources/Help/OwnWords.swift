import Foundation

/// Sentences someone has already written that could start an activity. They're
/// always brought back exactly as written, with the day they're from. Apple
/// Intelligence only picks from a numbered list, so it can't add its own.
enum OwnWords {
    struct Line: Identifiable, Hashable {
        let words: String
        let date: Date
        var areas: [String] = []
        var id: String { words }
    }

    /// Finished text to look in, before it's cut into sentences.
    struct Source {
        var text: String
        var date: Date
        var areas: [String] = []
    }

    /// What to look for, for each activity that begins with a person's own
    /// words. One that isn't here, such as Mine to move, begins empty.
    static let looksFor: [String: String] = [
        "howIWantToFeel": "a good feeling in their body or mind, or how they would like to feel",
        "whatMovesMe": "a reason they want something, or why it matters to them",
        "whatRefillsMe": "something that gave them energy or rest",
        "usedToLove": "something they enjoyed or used to enjoy doing",
        "weekendByHand": "something they enjoyed doing or would enjoy doing",
        "aSmallTry": "an idea or a wish they have not tried yet",
        "workAnyway": "a part of work they enjoyed or were proud of",
    ]

    /// The most that fits beside the question in the model's memory.
    static let most = 40

    /// The sentences worth showing the model: short, whole, newest first, and
    /// the ones about this part of life before the rest. Hard words stay out.
    static func lines(from sources: [Source], area: String? = nil) -> [Line] {
        var seen = Set<String>()
        var found: [Line] = []
        for source in sources.sorted(by: { $0.date > $1.date }) {
            // One hard line keeps the whole answer out.
            guard !isHard(source.text) else { continue }
            for words in sentences(in: source.text) where seen.insert(words.lowercased()).inserted {
                found.append(Line(words: words, date: source.date, areas: source.areas))
            }
        }
        guard let area else { return Array(found.prefix(most)) }
        let near = found.filter { $0.areas.contains(area) }, far = found.filter { !$0.areas.contains(area) }
        return Array((near + far).prefix(most))
    }

    private static func isHard(_ text: String) -> Bool {
        Care.isNeeded(for: text) || (Feeling.isMain(in: text) && !Feeling.isGood(text))
    }

    /// Whole sentences of 3 to 24 words.
    static func sentences(in text: String) -> [String] {
        var all: [String] = []
        for part in text.components(separatedBy: .newlines) {
            var current = ""
            let letters = Array(part)
            for (index, letter) in letters.enumerated() {
                current.append(letter)
                guard ".!?…".contains(letter) else { continue }
                let rest = letters[(index + 1)...]
                // "3.5 miles" and "a.m. walk" aren't ends.
                guard rest.isEmpty || (rest.first == " " && rest.first { $0 != " " }?.isLowercase == false),
                      !["mr.", "mrs.", "ms.", "dr.", "st."].contains(where: { (" " + current.lowercased()).hasSuffix(" " + $0) }) else { continue }
                all.append(current)
                current = ""
            }
            all.append(current)
        }
        return all.map { $0.trimmingCharacters(in: .whitespaces) }.filter {
            let count = $0.split(separator: " ").count
            return (3...24).contains(count) && !$0.hasSuffix("?")
        }
    }

    // MARK: What Apple Intelligence is asked

    static let instructions = "You pick lines from a numbered list. You only answer with numbers, never with advice or comments."

    static func prompt(_ looksFor: String, lines: [Line]) -> String {
        """
        These are lines one person wrote in their journal:
        \(lines.enumerated().map { "\($0.offset + 1). \($0.element.words)" }.joined(separator: "\n"))

        Which lines plainly say \(looksFor)? Leave out worries, chores and plans. \
        Answer with up to 3 numbers, the best first, separated by commas. If no line fits, answer none.
        """
    }

    /// The lines it picked. Anything that isn't a number on the list is left out.
    static func read(_ reply: String, from lines: [Line]) -> [Line] {
        var picked: [Line] = []
        // "2 and 4" and "2 4" are lists too, as long as there's nothing else in them.
        let list = reply.replacingOccurrences(of: " and ", with: ", ")
        let isBare = !list.contains(where: \.isLetter)
        for part in list.split(whereSeparator: { ",;\n".contains($0) || (isBare && $0 == " ") }) {
            // "4", "4." and "4. The words again" all mean line 4.
            let digits = part.drop { !$0.isLetter && !$0.isNumber }.prefix { $0.isNumber }
            guard let number = Int(digits), lines.indices.contains(number - 1), !picked.contains(lines[number - 1]) else { continue }
            picked.append(lines[number - 1])
        }
        return Array(picked.prefix(3))
    }
}
