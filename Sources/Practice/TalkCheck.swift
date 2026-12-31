#if DEBUG
import SwiftData
import SwiftUI

/// Only in builds run from Xcode: the conversation on Today, with what Apple
/// Intelligence was asked, what it answered and how long it took. Nothing here
/// is kept.
struct TalkCheck: View {
    @Query(sort: \Season.startedAt, order: .reverse) private var seasons: [Season]
    @Query private var notes: [Note]
    @State private var words = ""
    @State private var first = ""
    @State private var exchanges: [Talk.Exchange] = []
    @State private var latest: Placer.TalkAnswer?
    @State private var log: [String] = []
    @State private var isThinking = false
    @State private var usesSeason = true
    @State private var showsPrompt = false

    private let ideas = ["I want to get back in shape this year", "I'm so tired and I didn't do any of it", "I ran the whole loop without stopping", "How do I stay motivated in February?"]

    private var facts: Talk.Facts {
        let season = usesSeason ? seasons.first { $0.endedAt == nil } : nil
        return .init(season, page: season.flatMap { SeasonHelp.habit(of: $0, in: notes) }, isGrowing: usesSeason && Habit.growing(in: notes) != nil)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Say something the way you would on Today, and see how Apple Intelligence answers. Nothing is saved, and it all stays on this device.")
                    .font(.lfBody)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
                if let reason = Placer.unavailableReason { Text(reason).font(.lfBodyMedium).lineSpacing(3) }
                Toggle("Let it know about my season", isOn: $usesSeason).toggleStyle(.switch).font(.lfBodyMedium)
                if first.isEmpty {
                    WrapLayout(spacing: 8) {
                        ForEach(ideas, id: \.self) { idea in Button(idea) { words = idea }.buttonStyle(ChipStyle(isOn: words == idea)) }
                    }
                } else {
                    Text(first).font(.lfBody).lineSpacing(3)
                    ForEach(Array(exchanges.enumerated()), id: \.offset) { _, each in
                        Quoted(words: each.question, note: "Lifeform, \(each.move.rawValue)")
                        Text(each.answer).font(.lfBody).lineSpacing(3)
                    }
                }
                if let latest { answer(latest) }
                if Care.isNeeded(for: words) { Text("On Today, these words bring help first and aren't sent to Apple Intelligence.").font(.lfCallout) }
                if latest?.move != .wrap {
                    LineField(label: first.isEmpty ? "What's going on in your life?" : "What would you say back?", prompt: "Your own words", text: $words)
                    Button(isThinking ? "Thinking…" : "Send") { Task { await send() } }
                        .buttonStyle(.ink)
                        .disabled(isThinking || words.trimmed.isEmpty || Care.isNeeded(for: words))
                }
                if !log.isEmpty {
                    WrapLayout(spacing: 10) {
                        ShareLink("Share these details", item: log.joined(separator: "\n\n")).buttonStyle(OutlineButtonStyle(isSmall: true))
                        Button("Start again", action: clear).buttonStyle(OutlineButtonStyle(isSmall: true)).disabled(isThinking)
                    }
                    Text("The details hold what you typed here and what it knows of your season.").font(.lfCaption).foregroundStyle(.secondary)
                }
            }
            .column()
        }
        .background(Paper())
        .navigationTitle("Try the conversation")
        .onChange(of: usesSeason) { clear() }
    }

    private func answer(_ answer: Placer.TalkAnswer) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(answer.shown).font(.lfTitle3.weight(.bold)).lineSpacing(4)
            Text("\(answer.reply == nil ? "A set question. \(answer.problem)" : "Written by Apple Intelligence.") Kind: \(answer.move.rawValue). \(answer.seconds.formatted(.number.precision(.fractionLength(1)))) seconds.")
                .font(.lfCaption)
                .foregroundStyle(.secondary)
            if let offer = Talk.offer(first: first, exchanges: exchanges, facts: facts, isMoment: answer.reply?.isMoment ?? false, passed: []) {
                Text("It would offer: \(offer.title)").font(.lfCaption).foregroundStyle(.secondary)
            }
            Button(showsPrompt ? "Hide details" : "Details") { showsPrompt.toggle() }.buttonStyle(.borderless).font(.lfCallout).foregroundStyle(Theme.tealLabel)
            if showsPrompt { Text("It answered:\n\(answer.raw)\n\nIt was asked:\n\(answer.prompt)").font(.lfCaption).lineSpacing(3) }
        }
        .textSelection(.enabled)
    }

    private func clear() {
        words = ""
        first = ""
        exchanges = []
        latest = nil
        log = []
    }

    private func send() async {
        let said = words.trimmed
        words = ""
        if first.isEmpty { first = said } else if let latest { exchanges.append(.init(move: latest.move, question: latest.shown, answer: said)) }
        latest = nil
        isThinking = true
        defer { isThinking = false }
        let move = Talk.move(first: first, exchanges: exchanges, facts: facts)
        let answer = await Placer.talk(move, first: first, exchanges: exchanges, facts: facts)
        latest = answer
        log.append("Said: \(said)\nKind: \(move.rawValue)\nShown: \(answer.shown)\nAnswered: \(answer.raw)\nProblem: \(answer.problem)\nSeconds: \(answer.seconds)")
    }
}
#endif
