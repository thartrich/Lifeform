import Foundation
import FoundationModels

/// Asks Apple Intelligence where someone's words belong. It runs on this
/// device and nothing is sent anywhere. It never rewrites them
/// or moves them: it picks from the places on offer, and the person decides.
/// It answers only in the conversation on Today. See Talk.swift.
enum Placer {
    /// nil when Apple Intelligence is ready. Otherwise the plain reason, in
    /// words that say what still works.
    static var unavailableReason: String? {
        Assist.shared.isOn ? deviceReason : "Apple Intelligence is off in Lifeform's settings, so you choose where your words go."
    }

    /// False only on a device that can't run it at all.
    static var canEverRun: Bool {
        if case .unavailable(.deviceNotEligible) = SystemLanguageModel.default.availability { return false }
        return true
    }

    /// The same, whatever they chose in Lifeform's own settings.
    static var deviceReason: String? {
        let model = SystemLanguageModel.default
        switch model.availability {
        case .available:
            return model.supportsLocale(Locale.current)
                ? nil : "Apple Intelligence doesn't support this device's language yet, so you choose where your words go."
        case .unavailable(.appleIntelligenceNotEnabled):
            return "Apple Intelligence is off, so you choose where your words go. You can turn it on in \(settingsName)."
        case .unavailable(.modelNotReady):
            return "Apple Intelligence is still getting ready on this device. Until then, you choose where your words go."
        case .unavailable(.deviceNotEligible):
            return "This device doesn't support Apple Intelligence, so you choose where your words go."
        case .unavailable:
            return "Apple Intelligence isn't available right now, so you choose where your words go."
        }
    }

    /// Off for the whole device, while Lifeform is still set to use it.
    static var isOff: Bool {
        guard Assist.shared.isOn else { return false }
        if case .unavailable(.appleIntelligenceNotEnabled) = SystemLanguageModel.default.availability { return true }
        return false
    }

    private static var settingsName: String {
        #if os(macOS)
        "System Settings"
        #else
        "the Settings app"
        #endif
    }

    /// Loads the model while they type, so the first guess isn't slow.
    @MainActor
    static func prepare() {
        guard warm == nil, unavailableReason == nil else { return }
        let session = LanguageModelSession(model: model, instructions: sorter)
        session.prewarm()
        warm = session
    }

    @MainActor private static var warm: LanguageModelSession?

    /// Plain words are asked for and read here, because the model turns down
    /// more painful subjects, such as grief, when it has to fill in a form.
    private static var model: SystemLanguageModel { SystemLanguageModel(guardrails: .permissiveContentTransformations) }

    private static let sorter = "You sort short texts into categories. You only answer with the category, never with advice or comments."

    /// Its best guess. It asks a short question first and a shorter one if the
    /// answer can't be read, and gives up only when both fail.
    @MainActor
    static func guess(_ words: String, places: [Place], season: Season?) async -> Result<Guess, Miss> {
        let store = AreaStore.shared
        let areas = store.all.map { Guess.Option(id: $0, name: store.name(of: $0)) }
        let said = String(words.prefix(1_500))
        var miss: Miss
        do {
            let reply = try await ask(question(said, places: places, areas: areas, commitment: season?.commitment.trimmed ?? ""))
            if var guess = Guess.read(reply, of: said, places: places, areas: areas) {
                // A hard feeling said plainly gets a question, whatever the model made of it.
                if Feeling.isMain(in: said), !Feeling.isGood(said), [.note, .milestone, .activity, .page].contains(guess.place) {
                    guess = Guess(place: .page, area: guess.area, isFeeling: true)
                }
                // No area is fine. The question comes first, and they can choose one later.
                guess.isClear = guess.place == .page || guess.place == .note
                if guess.place == .activity { guess.activityID = await activity(for: said) }
                return .success(guess)
            }
            miss = Miss(unreadable: reply)
        } catch {
            miss = Miss(error)
        }
        guard miss.reason != .language, miss.reason != .notReady else { return .failure(miss) }

        // Anything can be a note, so the area is all that's left to find.
        do {
            let reply = try await ask("""
            Text: \(said)

            Which one is the text about: \(areas.map(\.name).joined(separator: ", ")), or none? Answer with that one only.
            """)
            return .success(Guess(place: .note, area: Feeling.pointsNowhere(said) ? nil : Guess.pick(reply, from: areas)))
        } catch {
            return .failure(miss.reason == .unreadable ? Miss(error) : miss)
        }
    }

    private static func question(_ said: String, places: [Place], areas: [Guess.Option], commitment: String) -> String {
        var kinds = ["feeling = says how they feel, such as stuck, tired or worried, more than what they want",
                     "keep = something they want to start, reach, change or work on over time, such as a goal",
                     "note = something that happened, a passing thought or one small thing to do"]
        if places.contains(.milestone) { kinds.append("milestone = something they finally did or reached, that they worked towards") }
        kinds.append("line = one lasting sentence for how a part of life should be")
        if places.contains(.form) { kinds.append("change = the commitment is too much, too little or no longer fits") }
        kinds.append("activity = torn between choices, and wants to work it out")

        var examples = ["\"I'm worn out and I don't know why\" is feeling", "\"I'd like to start painting again\" is keep", "\"I should call my brother back\" is note", "\"Slow weekends, with the phone in a drawer\" is line"]
        if places.contains(.form) { examples.append("\"Every morning is too much right now\" is change") }
        if places.contains(.milestone) { examples.append("\"I ran the whole loop without stopping\" is milestone") }
        examples.append("\"I can't decide what to say no to\" is activity")

        return """
        Places:
        \(kinds.joined(separator: "\n"))

        Examples:
        \(examples.joined(separator: "\n"))

        Parts of life: \(areas.map(\.name).joined(separator: ", "))
        \(commitment.isEmpty ? "" : "Commitment: \(commitment.prefix(200))\n")
        Text: \(said)

        Always choose the closest place. Choose a part of life only when words in the text clearly point to it. \
        A feeling alone could be about any part of life, so its area is none. Answer in three lines:
        place: \(([Guess.feeling] + places.map(\.keyword)).joined(separator: " or "))
        area: a part of life from the list, or none
        clue: the words in the text that point to that part of life, copied exactly, or none
        """
    }

    /// What the conversation on Today asks next, and how it came to it.
    struct TalkAnswer {
        let move: Talk.Move
        /// False when the question is asked as Lifeform wrote it.
        let isFitted: Bool
        let shown: String
        // To look at when something needs fixing.
        var raw = ""
        var prompt = ""
        var problem = ""
        var seconds = 0.0
    }

    /// A question in a few seconds, always. Words that may mean danger never
    /// reach the model.
    @MainActor
    static func talk(_ move: Talk.Move, first: String, exchanges: [Talk.Exchange], facts: Talk.Facts) async -> TalkAnswer {
        let set = Talk.question(move, first: first, exchanges: exchanges, facts: facts)
        func plain(_ problem: String) -> TalkAnswer { TalkAnswer(move: move, isFitted: false, shown: set, problem: problem) }
        guard !move.isSet else { return plain("Lifeform always says this one itself.") }
        if let reason = unavailableReason { return plain(reason) }
        guard !([first] + exchanges.map(\.answer)).contains(where: { Care.isNeeded(for: $0) }) else { return plain("Help comes first.") }
        let prompt = Talk.prompt(move, first: first, exchanges: exchanges, facts: facts)
        let start = Date()
        var problem = ""
        let raw = await quickly {
            do {
                return try await ask(prompt, as: Talk.instructions, temperature: 0.4)
            } catch {
                problem = Miss(error).detail
                throw error
            }
        } ?? ""
        let fitted = raw.isEmpty ? nil : Talk.read(raw, for: move, first: first, exchanges: exchanges)
        let seconds = Date().timeIntervalSince(start)
        if fitted == nil, problem.isEmpty { problem = raw.isEmpty ? "It took too long." : "Its question wasn't clear enough to ask." }
        return TalkAnswer(move: move, isFitted: fitted != nil, shown: fitted ?? set, raw: raw, prompt: prompt, problem: problem, seconds: seconds)
    }

    /// Which of someone's own sentences reads most like something they live by.
    /// nil when it says none does. If it can't be asked, the first stands.
    @MainActor
    static func livedLine(from lines: [String], otherwise first: String) async -> String? {
        guard unavailableReason == nil else { return first }
        let prompt = """
        Sentences one person wrote:
        \(lines.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n"))

        A principle is a sentence about how someone wants to live, true on any day. "Rest is part of the work" is one. \
        "I went to the store" isn't. Which sentence reads most like a principle? Answer with its number only, or none.
        """
        guard let reply = await quickly({ try await ask(prompt, as: "You pick one sentence from a list. You only answer with its number, or none.") }) else { return first }
        guard let digits = reply.split(whereSeparator: { !$0.isNumber }).first, let number = Int(digits), lines.indices.contains(number - 1) else { return nil }
        return lines[number - 1]
    }

    /// Which question comes next. nil when it can't tell, and then they come
    /// in their set order.
    @MainActor
    static func next(about first: String, answer: String, questions: [String]) async -> NextQuestion? {
        let prompt = NextQuestion.prompt(about: first, answer: answer, questions: questions)
        guard let reply = try? await ask(prompt, as: NextQuestion.instructions) else { return nil }
        return NextQuestion.read(reply, answer: answer, questions: questions.count)
    }

    /// Where a guided month starts from, or nil when it can't tell.
    @MainActor
    static func begin(_ words: String) async -> MonthReading? {
        let store = AreaStore.shared
        let areas = store.all.map { Guess.Option(id: $0, name: store.name(of: $0)) }
        let said = String(words.prefix(1_000))
        guard let reply = try? await ask(MonthReading.prompt(said, areas: areas.map(\.name))) else { return nil }
        return MonthReading.read(reply, of: said, areas: areas)
    }

    /// Kinds of places to look for, or none when it can't tell. The step stays
    /// on this device, and only plain words for places are let through.
    @MainActor
    static func searches(for step: String, _ outing: Outing, sort: Outing.Sort) async -> [String] {
        let reply = await quickly { try await ask(outing.searchPrompt(step, sort: sort), as: Outing.instructions) }
        return reply.map { Outing.readSearches($0, step: step) } ?? []
    }

    /// Which of the places found fit best, by their place in the list, so it
    /// can never add one of its own.
    @MainActor
    static func picks(for step: String, _ outing: Outing, sort: Outing.Sort, from places: [String]) async -> [Int] {
        let reply = await quickly { try await ask(outing.pickPrompt(step, sort: sort, places: places), as: Outing.instructions) }
        return reply.map { Outing.readPicks($0, of: places.count) } ?? []
    }

    /// Up to three lines of theirs that say what an activity is looking for,
    /// exactly as written. nil when it didn't answer.
    @MainActor
    static func ownWords(for looksFor: String, from lines: [OwnWords.Line]) async -> [OwnWords.Line]? {
        guard !looksFor.isEmpty, !lines.isEmpty else { return [] }
        let reply = await quickly { try await ask(OwnWords.prompt(looksFor, lines: lines), as: OwnWords.instructions) }
        return reply.map { OwnWords.read($0, from: lines) }
    }

    /// A few seconds at most, and nil when it isn't ready.
    @MainActor
    private static func quickly(_ work: @escaping @MainActor () async throws -> String) async -> String? {
        guard unavailableReason == nil else { return nil }
        let asking = Task { try? await work() }
        let clock = Task {
            try? await Task.sleep(for: .seconds(8))
            if !Task.isCancelled { asking.cancel() }
        }
        let reply = await asking.value
        clock.cancel()
        return reply
    }

    /// The activity that fits best, or nil to let them choose.
    @MainActor
    private static func activity(for said: String) async -> String? {
        let offered = Activity.offered
        let reply = try? await ask("""
        Activities:
        \(offered.map { "\($0.title): \($0.summary)" }.joined(separator: "\n"))

        Text: \(said)

        Which activity fits the text best? Answer with its name only.
        """)
        return reply.flatMap { Guess.pick($0, from: offered.map { Guess.Option(id: $0.id, name: $0.title) }) }
    }

    /// A new session each time, so nothing they wrote before is remembered.
    @MainActor
    private static func ask(_ question: String, as instructions: String = sorter, temperature: Double = 0.1) async throws -> String {
        // The one door every question goes through, so off is off.
        guard Assist.shared.isOn else { throw CancellationError() }
        let session = LanguageModelSession(model: model, instructions: instructions)
        return try await session.respond(to: question, options: GenerationOptions(temperature: temperature)).content
    }
}
