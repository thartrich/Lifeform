import Foundation

/// Every question and line of the guided month. This is the place to reword
/// it. Answers keep the question as it was asked, so changing one here leaves
/// what's already written as it was.
enum MonthWords {
    // MARK: The opening

    static func wish(_ name: String) -> String {
        name.isEmpty ? wish : "Good to meet you, \(name). \(wish)"
    }
    static let wish = "What would you like to be different a month from now?"
    static let wishHint = "A few words is plenty."
    static let unsure = "I'm not sure yet"
    /// Before the second question, when there are no words to quote.
    static let unsureStart = "That's a fine place to start."
    /// The second question when Apple Intelligence can't pick one.
    static let plainQuestion = "What's that like right now?"

    static let offer = "Would you like to stay with this for a month or so?"
    static let offerDetail = "One small question at a time, each picking up from what you said. If life gets busy, it waits."

    // What comes with each pace. Evening and Sunday reminders look back on an
    // intention, so they only come when one was set.
    static let daysDetail = "A reminder in the morning, and in the evening when you've set an intention. After the first part, just mornings"
    static func weeklyDetail(begin: String, lookBack: String) -> String {
        "A reminder on \(begin) to begin, and on \(lookBack) to look back if you've set an intention"
    }

    // MARK: The questions

    /// What one way of starting is asked. The ways have no names in the app.
    struct Questions {
        /// The answer that leads here without Apple Intelligence.
        let plainAnswer: String
        /// The first is the second question of the opening.
        let notice: [String]
        let choose: [String]
        /// To carry before the small step, and once it's been tried.
        let beforeStep: [String]
        let afterStep: [String]
        /// These ask for the small step. The first follows their first words.
        let step: [String]
        let keep: [String]
    }

    static func questions(for path: MonthPath) -> Questions {
        switch path {
        case .missing:
            Questions(plainAnswer: "I miss it",
                      notice: ["When did you last have that?", "What was different then?"],
                      choose: ["What does it give you that nothing else does?", "What would you defend, even if it cost you?"],
                      beforeStep: ["Where is there a little of it already?"],
                      afterStep: ["What helped, even a little?"],
                      step: ["What small piece of that could you have this week?"],
                      keep: ["What could make room for it?", "Who would you want beside you?"])
        case .tooMuch:
            Questions(plainAnswer: "It's too much",
                      notice: ["When does it take the most from you?", "What are you carrying that nobody asked you to?"],
                      choose: ["What would you rather give that time to?", "What could you say no to this week?"],
                      beforeStep: [],
                      afterStep: ["What happened when you did?"],
                      step: ["What's one part of it you could set down this week?"],
                      keep: ["What can rest for now?", "What do you want in its place?"])
        case .beginning:
            Questions(plainAnswer: "I haven't begun",
                      notice: ["What keeps drawing you to it?", "Who does something you'd like to try?"],
                      choose: ["What would you be glad you tried?", "What are you willing to be bad at for a while?"],
                      beforeStep: [],
                      afterStep: ["What surprised you?"],
                      step: ["What's the smallest way to begin this week?"],
                      keep: ["Is it still yours?", "What would you do next, with nobody watching?"])
        case .unsure:
            Questions(plainAnswer: "Hard to say",
                      notice: ["When did a day last feel like yours?", "What did you do because you thought you should?"],
                      choose: ["Whose life do you admire a part of, and which part?", "If you could keep one thing as it is, what would it be?"],
                      beforeStep: [],
                      afterStep: ["What did you notice?"],
                      step: ["What are you curious enough to try once this week?"],
                      keep: ["What do you want more of after this?", "What have you ruled out?"])
        }
    }

    /// One in each part is the same for everyone.
    static func forEveryone(_ part: MonthPart) -> String {
        switch part {
        case .notice: "What are you looking forward to today?"
        case .choose: "When were you last proud of how you acted?"
        case .attempt: "What gets in the way, most days?"
        case .keep: "What would you like to be able to say in three months?"
        }
    }

    // MARK: The parts

    static func name(isFirst: Bool) -> String { isFirst ? "Your first month" : "Your guided month" }

    static func title(_ part: MonthPart) -> String {
        switch part {
        case .notice: "Notice"
        case .choose: "Choose"
        case .attempt: "Try"
        case .keep: "Keep"
        }
    }

    static func detail(_ part: MonthPart, activity: String, words: String) -> String {
        switch part {
        case .notice: "Look at your life as it is. Nothing to fix yet."
        case .choose: "\(activity), then a principle in your own words."
        case .attempt: words.isEmpty ? "One small step, and how it went." : "“\(words)” gets one small step."
        case .keep: "A season, how you want to feel in it, and maybe a habit."
        }
    }

    // MARK: The last page

    static let ending = "Here's what you said, start to finish."
    static let onlyThink = "Just think about it, or write something."
    static let left = "The guide has stopped. Your pages are where you left them, and it's in Settings if you want it again."
    static let isDifferent = "Is it any different?"
    static let goingOn = "How would you like to go on?"
}

/// Where someone starts from, read from what they said first. It picks their
/// questions and is never shown. The raw names are saved.
enum MonthPath: String, Codable, CaseIterable {
    case missing, tooMuch, beginning, unsure
}

/// The four parts. The raw numbers are saved.
enum MonthPart: Int, Codable, CaseIterable {
    case notice, choose, attempt, keep

    var next: MonthPart? { MonthPart(rawValue: rawValue + 1) }
}

/// How much time someone gives it.
enum MonthPace: String, Codable {
    case days, weekly

    var rhythm: Rhythm { self == .weekly ? .weekly : .daily }
}
