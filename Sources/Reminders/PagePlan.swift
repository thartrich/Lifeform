import Foundation

/// Puts a page's small step into a notification that was going out anyway, on
/// the day it was meant for or the next one after. It never adds one, so the
/// frequency the person chose holds.
enum PagePlan {
    struct Page: Equatable {
        /// The page and its day, so a new day counts as a new time.
        let id: String
        let day: Date
    }

    /// Which note carries which page, by the note's place in the list. Each
    /// page is told once. `told` holds when each was last planned, and one whose
    /// time has passed has gone out.
    static func carry(_ pages: [Page], in notes: [ReminderPlan.Note], told: [String: Date], now: Date = Date()) -> [Int: Page] {
        var found: [Int: Page] = [:]
        for page in pages.sorted(by: { $0.day < $1.day }) {
            if let before = told[page.id], before <= now { continue }
            let next = notes.indices.first { index in
                let note = notes[index]
                // Looking back and the one after a quiet stretch keep their own words.
                return found[index] == nil && note.date > now && note.date >= page.day && (note.kind == .set || note.kind == .carry)
            }
            if let next { found[next] = page }
        }
        return found
    }
}
