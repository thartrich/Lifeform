#if DEBUG
import SwiftData
import SwiftUI

/// Only in builds run from Xcode: what Apple Intelligence would bring back
/// from the person's own words, to judge before it's part of an activity.
/// Nothing here is kept.
struct OwnWordsCheck: View {
    @Query(sort: \Entry.date, order: .reverse) private var entries: [Entry]
    @Query(sort: \Note.createdAt, order: .reverse) private var notes: [Note]

    @State private var looking = "howIWantToFeel"
    @State private var found: [OwnWords.Line] = []
    @State private var from: [OwnWords.Line] = []
    @State private var message = ""
    @State private var isLooking = false

    private var choices: [(id: String, title: String)] {
        [("howIWantToFeel", "How I want to feel")]
            + Activity.offered.filter { OwnWords.looksFor[$0.id] != nil && $0.id != "howIWantToFeel" }.map { ($0.id, $0.title) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Choose an activity to see which of your own lines it would begin with. Nothing is saved, and it all stays on this device.")
                    .font(.lfBody)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
                Picker("Activity", selection: $looking) {
                    ForEach(choices, id: \.id) { Text($0.title).tag($0.id) }
                }
                .fixedSize()
                Button(isLooking ? "Looking…" : "Look") { Task { await look() } }
                    .buttonStyle(.ink)
                    .disabled(isLooking)
                if !message.isEmpty { Text(message).font(.lfBody).lineSpacing(3) }
                if !found.isEmpty { list("It would bring back", found) }
                if !from.isEmpty {
                    list("The \(from.count) lines it chose from", from)
                }
            }
            .column()
        }
        .background(Paper())
        .navigationTitle("What it finds")
        .onChange(of: looking) { clear() }
    }

    private func list(_ title: String, _ lines: [OwnWords.Line]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if !title.isEmpty { Text(title).eyebrow() }
            ForEach(lines) { line in
                Quoted(words: line.words, note: line.date.formatted(.dateTime.month(.wide).day()))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func clear() {
        found = []
        from = []
        message = ""
    }

    private func look() async {
        clear()
        let lines = OwnWords.lines(from: OwnWords.sources(entries, notes))
        guard !lines.isEmpty else { return message = "There aren't any lines to look through yet." }
        if let reason = Placer.unavailableReason { return message = reason }
        isLooking = true
        defer { isLooking = false }
        let asked = looking
        let answer = await Placer.ownWords(for: OwnWords.looksFor[asked] ?? "", from: lines)
        guard asked == looking else { return }
        from = lines
        guard let answer else { return message = "Apple Intelligence didn't answer. Try again in a moment." }
        found = answer
        if found.isEmpty { message = "It found nothing that fits, so this activity would begin with blank cards." }
    }
}
#endif
