import Foundation

/// The guided pages of the workbook. They can be opened on any day and in any
/// order, left halfway and done again. Lifeform asks; the words are the person's.
enum Activity: String, CaseIterable, Identifiable {
    case whereIStand, gaveDrained, whatMovesMe

    var id: String { rawValue }

    var title: String {
        switch self {
        case .whereIStand: "Where I stand"
        case .gaveDrained: "What gave, what drained"
        case .whatMovesMe: "What moves me"
        }
    }

    var summary: String {
        switch self {
        case .whereIStand: "A few honest sentences on each area of your life."
        case .gaveDrained: "One moment that gave you energy, one that took it, and what to change."
        case .whatMovesMe: "Your reasons for a commitment, from within and from outside."
        }
    }

    /// When it tends to help.
    var moment: String {
        switch self {
        case .whereIStand: "Good at the start of a season"
        case .gaveDrained: "Good at the end of a week"
        case .whatMovesMe: "Good when it gets hard"
        }
    }

    var symbol: String {
        switch self {
        case .whereIStand: "location"
        case .gaveDrained: "bolt"
        case .whatMovesMe: "flame"
        }
    }

    /// The last question, which leaves the person with one small thing to do.
    var smallTryQuestion: String {
        switch self {
        case .whereIStand: "What's one small thing you could try for it?"
        case .gaveDrained: "What one thing could you change next week?"
        case .whatMovesMe: "What one change would give this commitment more of that?"
        }
    }

    /// The questions, before anything is written.
    func blankAnswers(areas: [String], commitment: String) -> [PageAnswer] {
        switch self {
        case .whereIStand:
            areas.map { PageAnswer(id: "area " + $0, label: $0, question: "Where does this stand right now, honestly?") }
                + [PageAnswer(id: "asking", label: "Reading it back", question: "Which one is asking for something from you?")]
        case .gaveDrained:
            [PageAnswer(id: "gave", label: "What gave", question: "What's one moment that gave you energy?"),
             PageAnswer(id: "gave around", label: "Around it", question: "What were you doing, where, and with whom?"),
             PageAnswer(id: "drained", label: "What drained", question: "What's one moment that drained you?"),
             PageAnswer(id: "drained around", label: "Around it", question: "What were you doing, where, and with whom?")]
        case .whatMovesMe:
            [PageAnswer(id: "commitment", label: "The commitment", question: "Which commitment is this about?", text: commitment),
             PageAnswer(id: "reasons", label: "Every reason", question: "What are all the reasons you want it? From within, from outside, any of them."),
             PageAnswer(id: "nobody", label: "Just for you", question: "Which would you still want if nobody ever knew?"),
             PageAnswer(id: "hard day", label: "On a hard day", question: "Which one would get you going on a hard day?")]
        }
    }
}

/// One question on a page, with what the person wrote.
struct PageAnswer: Codable, Hashable, Identifiable {
    var id: String
    var label: String
    var question: String
    var text: String = ""
}
