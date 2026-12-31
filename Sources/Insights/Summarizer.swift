import Foundation
import FoundationModels

/// What Apple Intelligence hands back for a day, week or month.
@Generable
struct ReflectionDraft {
    @Guide(description: "A calm, warm reflection of two to four sentences, spoken to the person as 'you'. Reuse their own words and images where you can. No judgement, no grading, no advice.")
    var summary: String

    @Guide(description: "Two to four recurring themes, each only a few words long.")
    var themes: [String]

    @Guide(description: "One gentle invitation for the next day, week or month. A single sentence in a quiet, Buddhist-leaning tone.")
    var invitation: String
}

/// On-device summaries with the Foundation Models framework. Nothing leaves the device.
enum Summarizer {
    /// nil when the model is ready, otherwise a short reason to show the person.
    static var unavailableReason: String? {
        guard Assist.shared.isOn else { return "Apple Intelligence is off in Lifeform's settings." }
        switch SystemLanguageModel.default.availability {
        case .available:
            return nil
        case .unavailable(.deviceNotEligible):
            return "This device doesn't support Apple Intelligence, so reflections aren't available here. Everything you write is still kept."
        case .unavailable(.appleIntelligenceNotEnabled):
            return "Turn on Apple Intelligence in Settings to see reflections."
        case .unavailable(.modelNotReady):
            return "Apple Intelligence is still getting ready on this device. Try again a little later."
        case .unavailable:
            return "Apple Intelligence isn't available right now."
        }
    }

    @MainActor
    static func reflect(on entries: [Entry], period: Period, label: String) async throws -> ReflectionDraft {
        guard Assist.shared.isOn else { throw CancellationError() }
        let principlesText = PrincipleStore.shared.all
            .map { "\($0.number). \($0.title): \"\($0.line)\"" }
            .joined(separator: "\n")

        let instructions = """
        You are a calm, quiet companion for a designer who is shaping their life with intention. \
        They answer a few short questions about their personal principles, set one intention, and later look back on it. \
        There are no right or wrong answers. Your job is to reflect back what is there, notice \
        patterns and how they are taking shape over time, and offer one gentle invitation. \
        Keep a Buddhist-leaning, grounded tone. Never judge, score, diagnose or lecture. Write short sentences that end in periods. Never use a dash.

        Their principles:
        \(principlesText.isEmpty ? "None written yet." : principlesText)
        """

        let session = LanguageModelSession(instructions: instructions)
        let prompt = """
        Reflect on this \(period.title.lowercased()) (\(label)). \
        There \(entries.count == 1 ? "is 1 entry" : "are \(entries.count) entries").

        \(transcript(of: entries))
        """
        let response = try await session.respond(to: prompt, generating: ReflectionDraft.self)
        var draft = response.content
        draft.summary = draft.summary.withoutDashes
        draft.themes = draft.themes.map(\.withoutDashes)
        draft.invitation = draft.invitation.withoutDashes
        return draft
    }

    /// Fits the entries into the on-device model's context window by trimming
    /// each answer to a share of a fixed character budget.
    private static func transcript(of entries: [Entry]) -> String {
        let budget = 6_000
        let pieces = max(1, entries.reduce(0) { $0 + $1.answers.count + 3 })
        let perPiece = max(80, budget / pieces)

        return entries.sorted { $0.date < $1.date }.map { entry in
            var lines = ["[\(entry.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))]"]
            for answer in entry.answers where !answer.text.isEmpty {
                lines.append("- \(answer.principleTitle). \(answer.question) \(clip(answer.text, to: perPiece))")
            }
            if !entry.intention.isEmpty {
                lines.append("- Intention: \(clip(entry.intention, to: perPiece))")
            }
            if let carried = entry.carried {
                lines.append("- Did they carry it, in their own judgement: \(carried.title)")
            }
            if !entry.areas.isEmpty {
                lines.append("- It touched: \(AreaStore.shared.names(of: entry.areas))")
            }
            if !entry.gave.isEmpty {
                lines.append("- What gave them energy: \(clip(entry.gave, to: perPiece))")
            }
            if !entry.drained.isEmpty {
                lines.append("- What drained them: \(clip(entry.drained, to: perPiece))")
            }
            return lines.joined(separator: "\n")
        }
        .joined(separator: "\n\n")
    }

    private static func clip(_ text: String, to limit: Int) -> String {
        text.count <= limit ? text : String(text.prefix(limit)) + "…"
    }
}
