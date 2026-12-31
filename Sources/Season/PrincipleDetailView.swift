import SwiftData
import SwiftUI

/// Everything about one principle: the line, where it comes from, what it asks,
/// what it's carrying this season and what the person said to it lately.
/// Sections with nothing in them stay away.
struct PrincipleDetailView: View {
    let id: String

    @Environment(\.dismiss) private var dismiss
    @Environment(\.principleStore) private var store
    @Query(sort: \Entry.date, order: .reverse) private var entries: [Entry]
    @Query private var seasons: [Season]

    private struct Said: Identifiable {
        let id: Int
        let date: Date
        let answer: Answer
    }

    /// The last three answers with words in them.
    private var lately: [Said] {
        var found: [Said] = []
        for entry in entries {
            for answer in entry.answers where answer.principleID == id && !answer.text.trimmed.isEmpty {
                found.append(Said(id: found.count, date: entry.date, answer: answer))
                if found.count == 3 { return found }
            }
        }
        return found
    }

    /// The open season, when it lives out this principle.
    private var season: Season? {
        seasons.first { $0.endedAt == nil && $0.principleIDs.contains(id) }
    }

    var body: some View {
        if let principle = store.principle(id: id) {
            ScrollView {
                details(of: principle).column()
            }
            .modifier(ScreenBars("Principle \(principle.number)", leave: "Done") {
                NavigationLink("Edit") { PrincipleEditView(principle: principle) }
            })
        } else {
            // Let go while editing, so there's nothing left to show.
            Paper().onAppear { dismiss() }
        }
    }

    private func details(of principle: Principle) -> some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 10) {
                PrincipleIcon(symbol: store.icons[principle.id] ?? SymbolMatcher.fallback, size: 48)
                    .padding(.bottom, 6)
                Text(principle.title).font(.title.weight(.heavy))
                if !principle.line.isEmpty {
                    Text(principle.line)
                        .font(.lfTitle3)
                        .fontWeight(.regular)
                        .lineSpacing(4)
                }
            }
            if let note = principle.note, !note.trimmed.isEmpty {
                section("Where it comes from") {
                    Text(note).font(.lfBody).lineSpacing(4)
                }
            }
            if !principle.questions.isEmpty {
                section("What it asks") {
                    ForEach(principle.questions, id: \.self) { question in
                        Text(question).font(.lfBody).lineSpacing(3)
                    }
                }
            }
            if let season {
                section("This season") {
                    Text(season.lookingOutFor.isEmpty ? season.title : season.lookingOutFor).font(.lfTitle3).lineSpacing(3)
                    if !season.mindset.isEmpty { Quoted(words: season.mindset, note: "How you say it to yourself") }
                    if !season.commitment.isEmpty { Quoted(words: season.commitment, note: "Commitment") }
                    let lately = season.felt.suffix(5)
                    if !lately.isEmpty { Quoted(words: lately.map(\.words).joined(separator: ", "), note: "How it's been feeling") }
                }
            }
            if !lately.isEmpty {
                section("What you said lately") {
                    ForEach(lately) { said in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(said.date.formatted(.dateTime.month(.wide).day()))
                                .font(.lfCaption)
                                .foregroundStyle(.secondary)
                            Text(said.answer.text).font(.lfBody).lineSpacing(3)
                        }
                    }
                }
            }
        }
        .textSelection(.enabled)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).eyebrow()
            content()
        }
    }
}
