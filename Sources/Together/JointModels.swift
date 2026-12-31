import Foundation
import SwiftData

// What everyone on a joint page shares. These live in a store of their own,
// and nothing here names or links to anything private, so a page could one day
// go to someone else's device without taking anything along. They're matched by
// key. Every field has a default, so what's saved keeps opening.

/// One thing two or more people design together.
@Model
final class JointPage {
    var key: String = ""
    var title: String = ""
    var createdAt: Date = Date()
    var finishedAt: Date?
    /// The latest time through the questions.
    var round: Int = 1
    /// Answers in this round stay folded away until everyone has had a turn.
    var isRoundOpen: Bool = true

    init(title: String) {
        self.key = UUID().uuidString
        self.title = title
    }
}

/// Someone on a page. The key could belong to a real account later.
@Model
final class JointPerson {
    var key: String = ""
    var pageKey: String = ""
    var name: String = ""
    /// The order they take turns in.
    var place: Int = 0
    /// The person whose device this is.
    var isOwner: Bool = false
    /// When they read where their words are kept and said they're in.
    var joinedAt: Date?

    init(pageKey: String, name: String, place: Int, isOwner: Bool = false) {
        self.key = UUID().uuidString
        self.pageKey = pageKey
        self.name = name
        self.place = place
        self.isOwner = isOwner
        self.joinedAt = isOwner ? Date() : nil
    }
}

/// One person's answer to one question. Empty when they left it open.
@Model
final class JointAnswer {
    var key: String = ""
    var pageKey: String = ""
    var personKey: String = ""
    var round: Int = 1
    /// Which question of the round.
    var place: Int = 0
    var question: String = ""
    var words: String = ""
    var date: Date = Date()

    init(pageKey: String, personKey: String, round: Int, place: Int, question: String, words: String) {
        self.key = UUID().uuidString
        self.pageKey = pageKey
        self.personKey = personKey
        self.round = round
        self.place = place
        self.question = question
        self.words = words
    }
}

/// A line everyone said yes to. A new one never writes over an old one.
@Model
final class JointLine {
    var key: String = ""
    var pageKey: String = ""
    var words: String = ""
    var step: String = ""
    /// The keys of the people who said yes.
    var yes: [String] = []
    var keptAt: Date = Date()
    /// When someone wanted another look. It never says who.
    var openedAt: Date?

    init(pageKey: String, words: String, step: String, yes: [String]) {
        self.key = UUID().uuidString
        self.pageKey = pageKey
        self.words = words
        self.step = step
        self.yes = yes
    }
}
