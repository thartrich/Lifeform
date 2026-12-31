import Foundation

/// A short conversation on Today that leads somewhere, unhurried. Inside a
/// season it moves something in that season along. Something else that came up
/// is kept with its own part of life. Without a season, it's how someone finds
/// the one they're in: what's going on, how they'd like to feel, and what the
/// next few months are about.
///
/// Lifeform decides which question comes next. Apple Intelligence only fits
/// that question to what was just said. When it declines, is slow or is off,
/// the question is asked as it's written here.
///
/// This is the place to reword what it's told and the questions.
enum Talk {
    /// What a question is for. The raw names are saved, so they never change.
    enum Move: String, Codable, CaseIterable {
        /// Which part of life is it about?
        case about
        /// Something specific: what happened, or why now.
        case example
        /// How would they like to feel? It can become a declaration.
        case wantFeel
        /// What are the next few months about? It can name a season.
        case months
        /// They couldn't say, so when was it last a bit better?
        case lastTime
        /// One tiny thing. It can become a habit.
        case tiny
        /// Is there someone they could tell? After words about worth, or having nobody.
        case someone
        /// What would make a hard day in a season a little easier?
        case ease
        /// What would help to hear on a hard day? It can become a mindset.
        case hardDay
        /// Where was there a little of the declaration?
        case little
        /// What they said and where it could go. It asks nothing.
        case wrap
        // From earlier conversations, which still open.
        case open, stay, asYouGo

        /// Said just as it's written, never by the model.
        var isSet: Bool { self == .about || self == .months || self == .someone || self == .wrap }
    }

    /// One question of Lifeform's and what they said to it.
    struct Exchange: Equatable {
        var move: Move
        var question: String
        var answer: String
    }

    /// What it may know: the season in their own words, and nothing else.
    struct Facts: Equatable {
        var hasSeason = false
        var name = ""
        var declaration = ""
        var mindset = ""
        /// The season's habit, or empty.
        var habit = ""
        /// One is growing somewhere, and one grows at a time.
        var isGrowing = false
        var principles: [String] = []
        /// The last few words for how it felt, the latest last.
        var lately: [String] = []
        /// The parts of life the season is for, its home first.
        var areas: [String] = []
        /// The part of life they're talking about, once it's clear.
        var topic = ""
    }

    /// The most it asks in one go.
    static let sitting = 6

    // MARK: Which question comes next

    static func move(first: String, exchanges: [Exchange], facts: Facts) -> Move {
        let said = [first] + exchanges.map(\.answer)
        let last = said.last ?? ""
        let asked = exchanges.map(\.move)
        guard exchanges.count < sitting else { return .wrap }
        // A person comes before any question about what's next.
        let isTender = said.contains(where: Care.isTender)
        if isTender, !asked.contains(.someone) { return .someone }
        let isHard = said.contains(where: Feeling.saysHard) || isTender

        if let want = exchanges.last(where: { $0.move == .wantFeel }) {
            if Ask.isUnsure(want.answer), !asked.contains(.lastTime) { return .lastTime }
            // Someone still low isn't asked for anything more.
            if isTender || isLow(last) || Ask.isUnsure(last) || asked.contains(.lastTime) { return .wrap }
            // One conversation isn't a season. The time ahead is.
            if !facts.hasSeason { return asked.contains(.months) ? .wrap : .months }
            return facts.isGrowing || asked.contains(.tiny) || !isForSeason(said, facts) ? .wrap : .tiny
        }

        // First, understand it. A hard day gets longer.
        if !asked.contains(.about), Feeling.pointsNowhere(first) { return .about }
        let understood = asked.filter { $0 != .someone }.count
        let unsure = Ask.isUnsure(last)
        if !asked.contains(.example), understood < (isHard ? 2 : 1), !unsure { return .example }

        guard facts.hasSeason, !facts.declaration.isEmpty, isForSeason(said, facts) else { return .wantFeel }
        // The season already says how they want to feel.
        if isHard {
            let next: Move = facts.mindset.isEmpty ? .hardDay : .ease
            return asked.contains(next) ? .wrap : next
        }
        if !facts.isGrowing { return asked.contains(.tiny) ? .wrap : .tiny }
        return asked.contains(.little) ? .wrap : .little
    }

    private static func isLow(_ words: String) -> Bool { Feeling.saysHard(words) || Care.isTender(words) }

    /// About the season they're in: it shares a telling word with it, names a
    /// part of life it's for, or is a feeling that could be about anything.
    static func isForSeason(_ said: [String], _ facts: Facts) -> Bool {
        guard facts.hasSeason else { return true }
        if !facts.topic.isEmpty, !facts.areas.isEmpty { return facts.areas.contains(facts.topic) }
        // A season that says nothing yet could be about this.
        if facts.declaration.isEmpty { return true }
        let season = [facts.name, facts.declaration, facts.mindset, facts.habit].joined(separator: " ")
        return said.allSatisfy(Feeling.pointsNowhere) || said.contains { words in
            MilestoneDraft.shared(words, season) > 0 || facts.areas.contains { words.localizedStandardContains($0) }
        }
    }

    /// Something else came up in a season, and they've said how they'd like it
    /// to feel. It may be big enough to be the season now. Words about worth
    /// are never met with that.
    static func couldBeSeason(first: String, exchanges: [Exchange], facts: Facts) -> Bool {
        let said = [first] + exchanges.map(\.answer)
        return facts.hasSeason && !exchanges.isEmpty && !isForSeason(said, facts) && !said.contains(where: Care.isTender)
    }

    // MARK: The way there

    /// Where the conversation is going, and how far along it is. nil when it
    /// isn't leading anywhere, and on a hard day until they've been heard.
    static func path(_ move: Move, first: String, exchanges: [Exchange], facts: Facts) -> (steps: [String], at: Int)? {
        let said = [first] + exchanges.map(\.answer)
        guard !facts.hasSeason, !said.contains(where: Care.isTender) else { return nil }
        let steps = ["What's going on", "How you'd like to feel", "The months ahead", "Your season"]
        switch move {
        case .about, .example, .open, .stay: return said.contains(where: Feeling.saysHard) ? nil : (steps, 0)
        case .wantFeel, .lastTime: return (steps, 1)
        case .months: return (steps, 2)
        case .wrap: return exchanges.contains { $0.move == .months && isUsable($0.answer) } ? (steps, 3) : nil
        default: return nil
        }
    }

    // MARK: The questions

    static func question(_ move: Move, first: String, exchanges: [Exchange], facts: Facts = Facts()) -> String {
        let said = [first] + exchanges.map(\.answer)
        let isHard = said.contains(where: isLow)
        switch move {
        case .about: return "Which part of your life is it mostly about?"
        case .example, .open, .stay:
            if isHard { return exchanges.isEmpty ? "What happened that brought this up?" : "When did you notice it most this week?" }
            if said.contains(where: Feeling.saysWant) { return "What's making you want that now?" }
            return isMoment(first) || said.contains(where: Feeling.namesGood) ? "What made that possible?" : "What stayed with you about that?"
        case .wantFeel: return isHard ? "If this got a little easier, how would you want to feel?" : "If this went well, how would you like to feel?"
        case .months: return facts.topic.isEmpty ? "What are the next few months about for you?" : "What are the next few months about for you in \(facts.topic)?"
        case .lastTime: return "When did it last feel a bit better, and where were you?"
        case .tiny: return "What's one tiny thing that could give you a little of that this week?"
        case .someone: return "That's a hard thing to feel, and it helps to have company in it. Is there one person you could tell, even a little?"
        case .ease: return "What would make today a little easier?"
        case .hardDay: return "What would help you to hear on a day like this?"
        case .little, .asYouGo: return facts.declaration.isEmpty ? "How has it been feeling as you go?" : "Where was there a little of how you want to feel this week?"
        case .wrap:
            if !facts.hasSeason, exchanges.contains(where: { $0.move == .months && isUsable($0.answer) }) { return "This sounds like the season you're in." }
            if facts.hasSeason, !isForSeason([first] + exchanges.map(\.answer), facts) { return "It's kept with its own part of your life. Your season stays as it is." }
            return "It's here, in your words."
        }
    }

    // MARK: Asking the model

    static let instructions = """
    You help with a journal. You're given one question to ask someone. Fit it to what they just said, so it's clearly about them.
    Ask one short, plain question, under 16 words, that they could answer with something specific.
    Ask only that. Don't describe or repeat their feelings back to them. Don't comfort, praise or give advice.
    Use everyday words. No metaphors. Never use a dash. End sentences with a period or a question mark.
    """

    static func prompt(_ move: Move, first: String, exchanges: [Exchange], facts: Facts) -> String {
        var known: [String] = []
        if move == .little || move == .tiny, !facts.declaration.isEmpty { known.append("How they want to feel this season: \(facts.declaration.prefix(200))") }
        if move == .little, !facts.habit.isEmpty { known.append("Their tiny habit: \(facts.habit.prefix(160))") }

        var talk = ["They said: \(first.prefix(900))"]
        for each in exchanges.suffix(3) {
            talk.append("You asked: \(each.question.prefix(200))")
            talk.append("They said: \(each.answer.prefix(600))")
        }
        return """
        \(known.isEmpty ? "" : known.joined(separator: "\n") + "\n\n")\(talk.joined(separator: "\n"))

        The question to ask: \(question(move, first: first, exchanges: exchanges, facts: facts))

        Here's how fitting works. If they said "My sister moved away" and the question is "What happened that brought this up?", \
        you'd ask: "What have you missed most since your sister moved?"

        Keep what the question is asking for. Answer with the question only.
        """
    }

    /// The question, once it's fit to show. nil when it isn't, and then it's
    /// asked as it's written above.
    static func read(_ raw: String, for move: Move, first: String, exchanges: [Exchange]) -> String? {
        var words = raw.split(whereSeparator: \.isNewline).map { String($0).trimmed }.joined(separator: " ").withoutDashes
            .trimmingCharacters(in: CharacterSet(charactersIn: " \t*_\"“”"))
        for label in ["question:", "reply:", "you asked:", "you'd ask:"] where words.lowercased().hasPrefix(label) {
            words = String(words.dropFirst(label.count)).trimmingCharacters(in: CharacterSet(charactersIn: " \t*_\"“”"))
        }
        // Only the question. What comes before it says their feelings back to
        // them in the same way each time.
        guard let end = words.firstIndex(of: "?") else { return nil }
        let before = words[..<end]
        let start = before.lastIndex { ".!".contains($0) }.map(words.index(after:)) ?? words.startIndex
        let asked = String(words[start...end]).trimmed
        let plain = asked.lowercased().replacingOccurrences(of: "’", with: "'")
        guard (3...24).contains(asked.split(separator: " ").count), let letter = asked.first else { return nil }
        let theirs = ([first] + exchanges.map(\.answer)).joined(separator: " ").lowercased()
        guard !vague.contains(where: { plain.contains($0) && !theirs.contains($0) }), !exchanges.contains(where: { $0.question.lowercased() == asked.lowercased() }) else { return nil }
        guard keeps(plain, move), !guesses(plain, said: [first] + exchanges.map(\.answer)) else { return nil }
        return letter.uppercased() + asked.dropFirst()
    }

    /// Questions nobody could answer, and things it's told never to say.
    private static let vague = ["part of your story", "unfold", "part of yourself", "part of you ", "sense of", "journey", "weight", "carrying", "holding space",
                                "sit with", "within you", "inner", "steady part", "resonate", "chapter",
                                "should you", "you should", "have you tried", "have you considered", "as an ai", "language model", "streak", "diagnos"]

    /// It still asks for the same thing.
    private static func keeps(_ plain: String, _ move: Move) -> Bool {
        let needs: [String] = switch move {
        case .wantFeel: ["feel"]
        case .tiny: ["tiny", "small", "little", "one thing"]
        case .lastTime: ["last", "when"]
        case .ease: ["easier", "ease", "help", "lighter"]
        case .hardDay: ["hear", "tell yourself", "say to yourself", "remind"]
        case .little: ["feeling", "little", "where", "when", "moment"]
        default: []
        }
        return needs.isEmpty || needs.contains(where: plain.contains)
    }

    /// It names a part of life they haven't.
    private static func guesses(_ plain: String, said: [String]) -> Bool {
        let theirs = said.joined(separator: " ").lowercased()
        return ["sister", "work", "job", "project", "family", "partner", "friend", "body", "exercise", "money", "goal"].contains { plain.contains($0) && !theirs.contains($0) }
    }

    // MARK: Where it could go

    /// Something they said that could take its place in the season, always in
    /// their exact words. They can change it, and nothing is kept until they do.
    enum Offer: Hashable {
        case season(name: String, declaration: String)
        case declaration(String), mindset(String), habit(String), feeling(String)
        /// Something else came up, and the season stays as it is.
        case page
        case moment

        var title: String {
            switch self {
            case .season(let name, _): name.isEmpty ? "Name the season you're in" : "Begin this season"
            case .declaration: "Make it your declaration"
            case .mindset: "Carry it as your mindset"
            case .habit: "Make it your tiny habit"
            case .feeling: "Keep it as how you feel"
            case .page: "Give it a page of its own"
            case .moment: "Mark this moment"
            }
        }
    }

    /// The one step that's open from here. It's always theirs to leave.
    static func offer(first: String, exchanges: [Exchange], facts: Facts, passed: Set<Offer>) -> Offer? {
        func answer(_ move: Move) -> String? {
            exchanges.last { $0.move == move && isUsable($0.answer) }?.answer.trimmed
        }
        let said = [first] + exchanges.map(\.answer)
        let isHard = said.contains(where: isLow)
        var open: [Offer] = []
        if let words = answer(.wantFeel) {
            if !facts.hasSeason { open.append(.season(name: answer(.months) ?? "", declaration: words)) }
            else if !isForSeason(said, facts) { open.append(.page) }
            else if facts.declaration.isEmpty {
                if let tiny = answer(.tiny), !facts.isGrowing, passed.contains(.declaration(words)) { open.append(.habit(tiny)) }
                open.append(.declaration(words))
            }
        } else if facts.hasSeason, !facts.declaration.isEmpty, !facts.isGrowing, let tiny = answer(.tiny) {
            open.append(.habit(tiny))
        }
        if facts.hasSeason, facts.mindset.isEmpty, let words = answer(.hardDay) { open.append(.mindset(words)) }
        if facts.hasSeason, isForSeason(said, facts), let feeling = said.reversed().first(where: isFeeling) { open.append(.feeling(feeling.trimmed)) }
        if isMoment(first), !isHard { open.append(.moment) }
        // Nothing of theirs to begin with yet, and on a hard day it waits.
        if !facts.hasSeason, !exchanges.isEmpty, !isHard { open.append(.season(name: "", declaration: "")) }
        // Once a season has begun from here, it isn't offered again.
        return open.first { offer in
            if case .season = offer { return !passed.contains { if case .season = $0 { true } else { false } } }
            return !passed.contains(offer)
        }
    }

    private static func isUsable(_ words: String) -> Bool {
        !words.trimmed.isEmpty && !Ask.isUnsure(words) && !words.trimmed.hasSuffix("?") && !isLow(words)
    }

    /// Short, and about how they feel.
    private static func isFeeling(_ words: String) -> Bool {
        words.split(separator: " ").count <= 8 && !Feeling.saysWant(words) && (Feeling.saysHard(words) || Feeling.namesGood(words))
    }

    /// Something they did that may be worth marking.
    static func isMoment(_ words: String) -> Bool {
        let plain = words.lowercased()
        return !isLow(words) && !Feeling.saysWant(words) && ["finally", "i finished", "i did it", "managed to", "made it", "first time", "without stopping", "i ran ", "we did it"].contains(where: plain.contains)
    }
}

extension Note {
    /// The conversation so far.
    var exchanges: [Talk.Exchange] {
        said.filter { $0.ask == .talk }.map { Talk.Exchange(move: $0.move ?? .open, question: $0.question, answer: $0.text) }
    }
}
