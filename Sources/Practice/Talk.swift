import Foundation

/// A short conversation on Today. Someone says what's going on, and Apple
/// Intelligence answers in a sentence or two with one question. Lifeform picks
/// the kind of answer from what it knows. The model only finds the words for it.
/// When it declines, is slow or is off, a set question takes its place.
///
/// This is the place to reword what it's told and the questions that stand in.
enum Talk {
    /// What an answer is for. The raw names are saved, so they never change.
    enum Move: String, Codable, CaseIterable {
        /// Follow what they said.
        case open
        /// They're having a hard time, so stay with it and lead nowhere.
        case stay
        /// How would they like to feel? It can become a declaration.
        case wantFeel
        /// One tiny thing. It can become a habit.
        case tiny
        /// What would help to hear on a hard day? It can become a mindset.
        case hardDay
        /// They're in the middle of a season, so how has it been feeling?
        case asYouGo
        /// Say back what matters, and ask nothing.
        case wrap
    }

    /// One answer of Lifeform's and what they said to it.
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
        var areas: [String] = []
    }

    /// Then it wraps up. The page can always go on.
    static let sitting = 4

    // MARK: Which kind of answer

    static func move(first: String, exchanges: [Exchange], facts: Facts) -> Move {
        let said = [first] + exchanges.map(\.answer)
        let last = said.last ?? ""
        let asked = Set(exchanges.map(\.move))
        if exchanges.count >= sitting || Ask.isUnsure(last) && exchanges.count >= 2 { return .wrap }
        // Hard words lately keep it from leading anywhere.
        if isHard(said) {
            if facts.hasSeason, facts.mindset.isEmpty, exchanges.count >= 2, !asked.contains(.hardDay) { return .hardDay }
            return .stay
        }
        let wants = said.contains(where: Feeling.saysWant)
        if wants, facts.declaration.isEmpty, !asked.contains(.wantFeel) { return .wantFeel }
        if facts.hasSeason, !facts.declaration.isEmpty, !facts.isGrowing, wants, !exchanges.isEmpty, !asked.contains(.tiny) { return .tiny }
        if facts.hasSeason, !asked.contains(.asYouGo), isAbout(last, facts) { return .asYouGo }
        return .open
    }

    /// Something hard in the last two things they said.
    static func isHard(_ said: [String]) -> Bool { said.suffix(2).contains(where: Feeling.saysHard) }

    /// It shares a telling word with the season, or names a part of life it's for.
    static func isAbout(_ words: String, _ facts: Facts) -> Bool {
        let season = [facts.name, facts.declaration, facts.mindset, facts.habit].joined(separator: " ")
        return MilestoneDraft.shared(words, season) > 0 || facts.areas.contains { words.localizedStandardContains($0) }
    }

    // MARK: Set questions

    static func fallback(_ move: Move, first: String, exchanges: [Exchange]) -> String {
        let last = exchanges.last?.answer ?? first
        let options: [String] = switch move {
        case .open: ["What's behind that?", "What matters most to you about it?", "What would you like to be different?", "What else is there?"]
        case .stay: Feeling.questions(for: last) + ["What do you need right now?"]
        case .wantFeel: ["If this went well, how would you like to feel?"]
        case .tiny: ["What's one tiny thing that could give you a little of that?"]
        case .hardDay: ["What would help you to hear on a day like this?"]
        case .asYouGo: ["How has it been feeling as you go?"]
        case .wrap: ["That's all kept, in your words."]
        }
        let asked = exchanges.map(\.question)
        return options.first { option in !asked.contains { $0.contains(option) } } ?? options[0]
    }

    // MARK: Asking the model

    static let instructions = """
    You are a calm companion inside a journal. Someone tells you what's going on in their life, and you answer them.
    Answer in one or two short sentences, in plain, warm words, speaking to them as "you".
    Use one of their own words. Ask at most one question.
    Never give advice, orders, praise, lists or medical facts. Never guess at things they didn't say.
    Never mention that you are an AI.
    """

    private static func aim(_ move: Move, _ facts: Facts) -> String {
        switch move {
        case .open: "Say one short thing that shows you heard them. Then ask one open question that helps them see it more clearly."
        case .stay: "They're having a hard time. Stay with the feeling. Don't suggest anything to do, change or plan. Ask one gentle question about it."
        case .wantFeel: "They want something to be different. Ask how they would like to feel if it went well."
        case .tiny: "Ask what one tiny thing, small enough for their worst day, could give them a little of the feeling they want."
        case .hardDay: "They're having a hard time. Ask what would help them to hear from themselves on a day like this."
        case .asYouGo: "Connect what they said to how they want to feel this season. Then ask how it has been feeling along the way."
        case .wrap: "Say in one sentence what seems to matter most to them here, in their own words. Don't ask anything."
        }
    }

    static func prompt(_ move: Move, first: String, exchanges: [Exchange], facts: Facts) -> String {
        var known: [String] = []
        if facts.hasSeason, move != .stay {
            if !facts.name.isEmpty { known.append("Their season: \(facts.name.prefix(80))") }
            if !facts.declaration.isEmpty { known.append("How they want to feel: \(facts.declaration.prefix(200))") }
            if !facts.habit.isEmpty { known.append("Their tiny habit: \(facts.habit.prefix(160))") }
            if !facts.lately.isEmpty { known.append("How it has felt lately: \(facts.lately.suffix(4).joined(separator: ", ").prefix(200))") }
        }
        if facts.hasSeason, !facts.mindset.isEmpty { known.append("What they tell themselves on a hard day: \(facts.mindset.prefix(200))") }
        if move != .stay, !facts.principles.isEmpty { known.append("What they live by: \(facts.principles.prefix(2).joined(separator: " / ").prefix(240))") }

        var talk = ["They said: \(first.prefix(900))"]
        for each in exchanges.suffix(3) {
            talk.append("You said: \(each.question.prefix(240))")
            talk.append("They said: \(each.answer.prefix(600))")
        }
        let isAsking = (exchanges.last?.answer ?? first).trimmed.hasSuffix("?")
        return """
        \(known.isEmpty ? "" : "What you know about them. Use it only if it fits:\n" + known.joined(separator: "\n") + "\n\n")\(talk.joined(separator: "\n"))

        \(isAsking ? "They asked you something. Answer it honestly in one short sentence first, or say you don't know. " : "")\(aim(move, facts))
        Answer in two lines:
        kind: did if they finished or reached something they worked towards, or other
        reply: your one or two sentences
        """
    }

    struct Reply: Equatable {
        var words: String
        /// They did something they worked towards, so it may be worth marking.
        var isMoment = false
    }

    /// The reply, once it's fit to show. nil when it isn't, and then a set
    /// question is asked. One that forgets its question is given a set one.
    static func read(_ raw: String, for move: Move, first: String, exchanges: [Exchange]) -> Reply? {
        var kind = ""
        var kept: [String] = []
        for line in raw.split(whereSeparator: \.isNewline).map({ String($0).trimmed }) {
            let parts = line.split(separator: ":", maxSplits: 1).map(String.init)
            let key = parts.first?.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " \t*_-•")) ?? ""
            if parts.count == 2, key == "kind" { kind = parts[1].lowercased() }
            else if parts.count == 2, key == "reply" { kept = [parts[1]] }
            else { kept.append(line) }
        }
        var words = kept.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " \t*_\"“”"))
        // One question at most, and nothing after it.
        if let mark = words.firstIndex(of: "?") { words = String(words[...mark]) }
        let hasQuestion = words.hasSuffix("?")
        guard words.count >= 8, words.count <= 280, !isOff(words, move: move, said: [first] + exchanges.map(\.answer)) else { return nil }
        guard !exchanges.contains(where: { $0.question.lowercased() == words.lowercased() }) else { return nil }
        if move == .wrap {
            guard !hasQuestion else { return nil }
        } else if !hasQuestion {
            words += " " + fallback(move, first: first, exchanges: exchanges)
        }
        return Reply(words: words, isMoment: kind.contains("did"))
    }

    /// Things it's told never to say, and says now and then.
    private static let never = ["you should", "you need to", "you must", "you have to", "as an ai", "i'm an ai", "i am an ai", "language model", "i can't help", "i cannot",
                                "i can't assist", "good job", "great job", "proud of you", "streak", "diagnos", "i know how you feel", "i know exactly", "their season", "they said", "kind:"]
    private static let leading = ["habit", "goal", "plan", "season", "routine", "exercise", "try to"]

    private static func isOff(_ words: String, move: Move, said: [String]) -> Bool {
        let plain = words.lowercased().replacingOccurrences(of: "’", with: "'")
        if never.contains(where: plain.contains) { return true }
        guard move == .stay else { return false }
        let theirs = said.joined(separator: " ").lowercased()
        return leading.contains { plain.contains($0) && !theirs.contains($0) }
    }

    // MARK: What could come of it

    /// Something they said that could take its place in the season, always in
    /// their exact words. They can change it, and nothing is kept until they do.
    enum Offer: Hashable {
        case season(declaration: String)
        case declaration(String), mindset(String), habit(String), feeling(String)
        case moment

        var title: String {
            switch self {
            case .season: "Make a season of this"
            case .declaration: "Make it your declaration"
            case .mindset: "Carry it as your mindset"
            case .habit: "Make it your tiny habit"
            case .feeling: "Keep it as how you feel"
            case .moment: "Mark this moment"
            }
        }
    }

    /// One at most, and usually none.
    static func offer(first: String, exchanges: [Exchange], facts: Facts, isMoment: Bool, passed: Set<Offer>) -> Offer? {
        let said = [first] + exchanges.map(\.answer)
        let hard = isHard(said)
        func isOpen(_ offer: Offer) -> Bool { !passed.contains(offer) }
        for each in exchanges.reversed() where !Ask.isUnsure(each.answer) && !each.answer.trimmed.hasSuffix("?") {
            let words = each.answer.trimmed
            let offer: Offer? = switch each.move {
            case .wantFeel where !hard && facts.declaration.isEmpty: facts.hasSeason ? .declaration(words) : .season(declaration: words)
            case .tiny where !hard && !facts.isGrowing: .habit(words)
            case .hardDay where facts.mindset.isEmpty: .mindset(words)
            default: nil
            }
            if let offer, isOpen(offer) { return offer }
        }
        if facts.hasSeason, let feeling = said.reversed().first(where: isFeeling), isOpen(.feeling(feeling.trimmed)) { return .feeling(feeling.trimmed) }
        if isMoment, !hard, isOpen(.moment) { return .moment }
        return nil
    }

    /// Short, and about how they feel.
    private static func isFeeling(_ words: String) -> Bool {
        words.split(separator: " ").count <= 8 && !Feeling.saysWant(words) && (Feeling.saysHard(words) || Feeling.namesGood(words))
    }
}

extension Note {
    /// The conversation so far.
    var exchanges: [Talk.Exchange] {
        said.filter { $0.ask == .talk }.map { Talk.Exchange(move: $0.move ?? .open, question: $0.question, answer: $0.text) }
    }
}
