import Foundation

/// The questions for something someone wants to keep going with. Lifeform asks
/// and never answers.
///
/// This is the place to reword them. Apple Intelligence picks the one in each
/// list that follows best, and without it the first is asked. "A different
/// question" moves on to the next. All but the opening ones may follow a
/// few of the person's own words, so they should read well after a quote.
/// Pages keep the question that was asked, so changing one here leaves what's already written as it was.
/// The raw names are saved, so they never change.
enum Ask: String, Codable, CaseIterable {
    case want, behind, before, step, how, fit
    /// These open instead when someone says how they feel.
    case feel, eased, need
    /// What they want to remember, when they finish. It isn't asked in turn.
    case remember
    /// About a habit that's growing. It isn't asked in turn either.
    case habit
    /// Carried for a day in the guided month. Those have a file of their own,
    /// and an answer leaves the page's own questions where they were.
    case month
    /// Part of a conversation on Today. See Talk.swift.
    case talk

    var questions: [String] {
        switch self {
        case .want: ["What would you like to be able to do?", "What would be different if this went well?"]
        case .behind: ["What's behind that?", "Why does that matter to you now?", "What would that give you?"]
        case .before: ["When did you last have that?", "What did it feel like?", "Where is there a little of that already?"]
        case .step: ["What small piece of this could you have this week?", "What's the smallest version that still counts?", "What could you do about that this week?"]
        case .how: ["How did it go?", "What did you notice?"]
        case .fit: ["What would fit a day like that?", "What would make it easier?", "What's the next small step?"]
        // The first follows the feeling they named. See Feeling.swift.
        case .feel: Feeling.questions(for: "")
        case .eased: ["When did it last feel different?", "What helps, even a little?", "What have you tried so far?"]
        case .need: ["What would you like instead?", "What do you need right now?", "What would make it lighter?"]
        case .habit: ["Does it happen without thinking?"]
        case .remember: ["What do you want to remember from this?"]
        case .talk: ["What's behind that?"]
        case .month: ["What are you looking forward to today?"]
        }
    }

    /// The answer becomes the page's next small step.
    var isStep: Bool { self == .step || self == .fit }

    /// What they want, what's behind it, when they had it before, then one
    /// small step. A feeling has its own three before the step. After that,
    /// how it went and what comes next, in turn.
    static func next(after last: Ask?) -> Ask {
        switch last {
        case nil: .want
        case .want: .behind
        case .behind: .before
        case .before: .step
        case .feel: .eased
        case .eased: .need
        case .need: .step
        case .step, .fit: .how
        case .how, .habit: .fit
        case .remember, .month, .talk: .step
        }
    }

    /// Enough for one sitting. The next question waits on the page.
    static let sitting = 4

    /// True when someone says they don't know and nothing more. Then it stops
    /// asking. Anything longer is an answer, and it's kept.
    static func isUnsure(_ words: String) -> Bool {
        var plain = words.lowercased().replacingOccurrences(of: "’", with: "'")
            .split { !($0.isLetter || $0 == "'") }.joined(separator: " ")
        for ending in [" yet", " right now", " really", " honestly"] where plain.hasSuffix(ending) {
            plain.removeLast(ending.count)
        }
        return ["i don't know", "don't know", "i dont know", "dont know", "i really don't know", "idk", "dunno", "i dunno",
                "not sure", "i'm not sure", "im not sure", "no idea", "i have no idea"].contains(plain)
    }
}

/// One answer on a page, with the question as it was asked.
struct Said: Codable, Hashable, Identifiable {
    var id = UUID()
    var date = Date()
    var ask: Ask
    var question: String
    var text: String
    /// The words of theirs it followed from.
    var quote: String?
    /// What a question on Today was for. nil on any other.
    var move: Talk.Move?

    /// The question as they saw it.
    var asked: String { quote.map { "“\($0)” \(question)" } ?? question }
}

/// When Today brings a page back.
enum AskAgain: String, CaseIterable, Identifiable {
    case sunday, week, never

    var id: Self { self }

    var title: String {
        switch self {
        case .sunday: "On Sunday"
        case .week: "In a week"
        case .never: "I'll come to it"
        }
    }

    /// The start of that day. "On Sunday" is always one still to come.
    func date(from now: Date = Date(), calendar: Calendar = .current) -> Date? {
        let today = calendar.startOfDay(for: now)
        switch self {
        case .sunday:
            return calendar.nextDate(after: today, matching: DateComponents(weekday: 1), matchingPolicy: .nextTime)
                .map(calendar.startOfDay)
        case .week: return calendar.date(byAdding: .day, value: 7, to: today)
        case .never: return nil
        }
    }
}
