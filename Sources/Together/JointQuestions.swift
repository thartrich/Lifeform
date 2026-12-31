import Foundation

/// What a joint page asks. This is the place to reword it, or to add or take
/// away a question. Everyone gets the same ones, in this order, and Apple
/// Intelligence never reads or picks them.
///
/// Ask about "you" or "us", never about the other person. Pages keep the
/// question as it was asked, so changing one here leaves old answers as they were.
enum JointQuestions {
    /// The first time through.
    static let opening = ["What would you love this to be?", "What's behind that for you?"]
    /// Every time after.
    static let later = ["How has this been for you?"]
    /// Before writing the line, once everyone's answers are showing.
    static let reading = "Read them out if you like. What do they share? What's different?"

    static func list(for round: Int) -> [String] { round <= 1 ? opening : later }

    /// Where an answer belongs if it moves to a page of the owner's own.
    static func ask(round: Int, place: Int) -> Ask {
        guard round <= 1 else { return .how }
        return place == 0 ? .want : .behind
    }
}
