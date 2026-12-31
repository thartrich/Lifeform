import Foundation

/// Which of our questions follows from someone's last answer, and the few
/// words of theirs it follows from. Apple Intelligence only picks. It never
/// writes a question, and words that aren't in the answer are left out.
struct NextQuestion: Equatable {
    var index: Int
    var quote: String?

    static let instructions = "You pick which question follows best from what someone said. You only answer in the form you're given, never with advice, comments or questions of your own."

    static func prompt(about first: String, answer: String, questions: [String]) -> String {
        """
        It began with: \(first.prefix(300))
        They just said: \(answer.prefix(1_000))

        Questions:
        \(questions.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n"))

        Answer in two lines:
        question: the number of the question that follows best from what they just said
        words: two to six words from what they just said that matter most, copied exactly
        """
    }

    /// nil when it doesn't name one of the questions.
    static func read(_ reply: String, answer: String, questions: Int) -> NextQuestion? {
        guard let number = value(of: "question", in: reply),
              let digits = number.split(whereSeparator: { !$0.isNumber }).first, let index = Int(digits),
              (1...max(1, questions)).contains(index) else { return nil }
        return NextQuestion(index: index - 1, quote: value(of: "words", in: reply).flatMap { phrase($0, in: answer) })
    }

    /// The words as the person wrote them, or nil when they didn't.
    static func phrase(_ words: String, in answer: String, atLeast shortest: Int = 4) -> String? {
        let edges = CharacterSet(charactersIn: " \t*_\"“”'‘’`.,;:!?-•…")
        let wanted = plain(words).trimmingCharacters(in: edges)
        guard wanted.count >= shortest, wanted.count <= 90 else { return nil }
        // The same length as the answer, so a place in one is a place in the other.
        let text = plain(answer)
        guard text.count == answer.count else { return nil }
        var from = text.startIndex
        while let found = text.range(of: wanted, options: .caseInsensitive, range: from..<text.endIndex) {
            let startsWord = found.lowerBound == text.startIndex || !isWord(text[text.index(before: found.lowerBound)])
            let endsWord = found.upperBound == text.endIndex || !isWord(text[found.upperBound])
            if startsWord, endsWord {
                let start = answer.index(answer.startIndex, offsetBy: text.distance(from: text.startIndex, to: found.lowerBound))
                let end = answer.index(start, offsetBy: text.distance(from: found.lowerBound, to: found.upperBound))
                return String(answer[start..<end])
            }
            from = text.index(after: found.lowerBound)
        }
        return nil
    }

    private static func isWord(_ character: Character) -> Bool { character.isLetter || character.isNumber }

    private static func plain(_ text: String) -> String {
        String(text.map { character -> Character in
            switch character {
            case "’", "‘": "'"
            case "“", "”": "\""
            case _ where character.isWhitespace: " "
            default: character
            }
        })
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
