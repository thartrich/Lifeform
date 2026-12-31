import Foundation
import FoundationModels

/// What Apple Intelligence suggests for a card. The choices come back as
/// words, and anything it makes up is ignored.
@Generable
struct CardIdea {
    @Guide(description: "The post. Two or three short, plain sentences in the first person, each ending in a period.")
    var post: String

    @Guide(description: "One picture, copied exactly from the list of pictures.")
    var picture: String

    @Guide(description: "One coloring, copied exactly from the list of colorings.")
    var coloring: String

    @Guide(description: "One lettering, copied exactly from the list of letterings.")
    var lettering: String

    @Guide(description: "One sky, copied exactly from the list of skies.")
    var sky: String
}

/// Drafts the post and picks a look, on this device. It's given only what the
/// card already shows and the part of life it's for.
enum CardWriter {
    static func canWrite(about words: CardWords) -> Bool {
        let said = [words.title, words.line, words.ending].joined(separator: " ")
        // Hard words aren't turned into a post by anyone but the person.
        return Summarizer.unavailableReason == nil && !words.isEmpty && !Care.isNeeded(for: said) && !Care.isTender(said)
    }

    /// The draft with a new post and look, or nil when there's nothing good to offer.
    @MainActor
    static func draft(from draft: CardDraft, area: String?, isOver: Bool) async -> (post: String, look: CardLook)? {
        let words = draft.face.words
        guard canWrite(about: words) else { return nil }
        let own = CardScene.own(area)
        let scenes = own.map { [$0] } ?? CardScene.allCases
        let colorings = Set(scenes.flatMap { $0.colors.map(\.name) }).sorted()

        let instructions = """
        You help someone share a season of their life with people they know. A season is a few months spent on one part of life. \
        You write the short post that goes above their card, as them, and choose how the card looks. \
        Use only what they tell you. Never add an event, a person, a number, a result or a plan they didn't mention. \
        Sound like a person talking, warm and plain. Don't sell, boast or give advice. Don't repeat their line word for word, since it's on the card. \
        No hashtags, no emoji, no quotation marks. Write short sentences that end in periods. Never use a dash.
        """
        let prompt = """
        \(isOver ? "They just finished this season." : "They are in this season now.")
        Its name: \(words.title.trimmed.isEmpty ? "none" : words.title.trimmed)
        Part of life: \(area.map { AreaStore.shared.name(of: $0) } ?? "not said")
        \(isOver ? "What they say about it" : "How they want to feel"): \(words.line.trimmed.isEmpty ? "not said" : words.line.trimmed)
        When: \(words.ending.trimmed.isEmpty ? "not said" : words.ending.trimmed)

        Pictures: \(scenes.map(\.title).joined(separator: ", "))
        Colorings: \(colorings.joined(separator: ", "))
        Letterings: \(CardLettering.allCases.map(\.title).joined(separator: ", "))
        Skies: \(CardSky.allCases.map(\.title).joined(separator: ", "))
        """
        guard let idea = try? await LanguageModelSession(instructions: instructions).respond(to: prompt, generating: CardIdea.self).content,
              !Task.isCancelled else { return nil }

        let scene = scenes.first { matches($0.title, idea.picture) } ?? draft.face.look.scene
        var look = CardLook(scene)
        look.coloring = scene.colors.firstIndex { matches($0.name, idea.coloring) } ?? 0
        look.lettering = CardLettering.allCases.first { matches($0.title, idea.lettering) } ?? scene.lettering
        look.sky = CardSky.allCases.first { matches($0.title, idea.sky) } ?? scene.sky
        return (clean(idea.post, given: prompt) ?? draft.post, look)
    }

    private static func matches(_ choice: String, _ said: String) -> Bool {
        said.trimmed.trimmingCharacters(in: .punctuationCharacters).lowercased() == choice.lowercased()
    }

    /// Without dashes, hashtags or quotation marks around it. nil when it's
    /// empty, runs on, or has a number they never said.
    static func clean(_ post: String, given: String) -> String? {
        let words = post.withoutDashes.split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.split(separator: " ").filter { !$0.hasPrefix("#") }.joined(separator: " ") }
            .joined(separator: "\n")
            .trimmingCharacters(in: CharacterSet(charactersIn: "\"“”").union(.whitespacesAndNewlines))
        guard !words.isEmpty, words.count <= 500 else { return nil }
        let said = Set(given.split { !$0.isNumber })
        guard words.split(whereSeparator: { !$0.isNumber }).allSatisfy(said.contains) else { return nil }
        return words
    }
}
