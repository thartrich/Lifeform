import Foundation
import FoundationModels

/// Asks Apple Intelligence where someone's words belong. It runs on this
/// device and nothing is sent anywhere. It never answers them, rewrites them
/// or moves them: it picks from the places on offer, and the person decides.
enum Placer {
    /// nil when Apple Intelligence is ready. Otherwise the plain reason, in
    /// words that say what still works.
    static var unavailableReason: String? {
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

    static var isOff: Bool {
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

    /// nil when it can't tell, or declines. Plain words are asked for and read
    /// here, because the model turns down more painful subjects, such as
    /// grief, when it has to fill in a form.
    @MainActor
    static func guess(_ words: String, places: [Place], season: Season?) async -> Guess? {
        let store = AreaStore.shared
        let areas = store.all.map { Guess.Option(id: $0, name: store.name(of: $0)) }
        let activities = Activity.offered
        let named = activities.map { Guess.Option(id: $0.id, name: $0.title) }

        var kinds = ["note: a thought, a feeling, a memory, a plan or a thing to do. When unsure, choose note.",
                     "line: a lasting wish for how one part of their life should be, usually starting with \"I want\"."]
        if places.contains(.form) {
            kinds.append("change: their commitment is too much, too little or no longer fits.")
        }
        kinds.append("activity: they are stuck, torn or unsure, and one of the activities would help them work it out.")

        let instructions = """
        You sort what a person wrote in their private journal app. You never reply to them or comment. \
        Their words can be about hard things such as grief, illness or worry. That is fine, and sorting them is safe.

        Choose one place:
        \(kinds.map { "- " + $0 }.joined(separator: "\n"))

        The activities:
        \(activities.map { "- \($0.title): \($0.summary)" }.joined(separator: "\n"))

        Answer with exactly these three lines and nothing else:
        place: one word from \(places.map(\.keyword).joined(separator: ", "))
        area: the part of life it is about, copied from their list, or none
        activity: the activity's name, copied from the list, or none
        """
        let commitment = season?.commitment.trimmed ?? ""
        let prompt = """
        The parts of their life: \(areas.map(\.name).joined(separator: ", "))
        \(commitment.isEmpty ? "" : "Their commitment: \(commitment.prefix(200))\n")
        What they wrote:
        \"\"\"
        \(words.prefix(1_500))
        \"\"\"
        """
        do {
            let model = SystemLanguageModel(guardrails: .permissiveContentTransformations)
            let session = LanguageModelSession(model: model, instructions: instructions)
            let reply = try await session.respond(to: prompt, options: GenerationOptions(temperature: 0.1))
            return Guess.read(reply.content, places: places, areas: areas, activities: named)
        } catch {
            return nil
        }
    }
}
