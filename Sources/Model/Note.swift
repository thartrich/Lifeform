import Foundation
import SwiftData

/// Something said on Today, word for word. It's saved the moment it's sent,
/// and waits on Today until the person says where it goes.
@Model
final class Note {
    var text: String = ""
    var createdAt: Date = Date()
    /// When the person kept it in their Log. nil while it waits.
    var keptAt: Date?
    /// What it's about, if they said.
    var areas: [String] = []

    init(_ text: String, createdAt: Date = Date()) {
        self.text = text
        self.createdAt = createdAt
    }
}

/// One line of the Log: a practice or a note.
enum LogItem: Hashable, Identifiable {
    case entry(Entry)
    case note(Note)

    var id: Self { self }

    var date: Date {
        switch self {
        case .entry(let entry): entry.date
        case .note(let note): note.createdAt
        }
    }

    var areas: [String] {
        switch self {
        case .entry(let entry): entry.areas
        case .note(let note): note.areas
        }
    }

    /// Newest first. A note that's still waiting on Today isn't in the Log yet.
    static func all(_ entries: [Entry], _ notes: [Note]) -> [LogItem] {
        let kept = notes.filter { $0.keptAt != nil }
        return (entries.map(LogItem.entry) + kept.map(LogItem.note)).sorted { $0.date > $1.date }
    }
}
