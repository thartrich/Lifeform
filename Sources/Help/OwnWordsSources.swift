import Foundation

extension OwnWords {
    /// Everything of theirs it may look in. Pages shared with someone else,
    /// resting pages and what drained them are left alone.
    static func sources(_ entries: [Entry], _ notes: [Note]) -> [Source] {
        var all: [Source] = []
        for entry in entries {
            all += (entry.answers.map(\.text) + [entry.intention, entry.gave]).map { Source(text: $0, date: entry.date, areas: entry.areas) }
        }
        for note in notes where note.jointKey.isEmpty && !note.isResting && !note.isFromSeason {
            all.append(Source(text: note.text, date: note.createdAt, areas: note.areas))
            all += note.said.map { Source(text: $0.text, date: $0.date, areas: note.areas) }
        }
        return all.filter { !$0.text.trimmed.isEmpty }
    }
}
