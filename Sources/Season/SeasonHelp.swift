import Foundation

/// A season heads for one declaration, in the person's own words, and what helps
/// them get there lives in the parts of life it leans on. They say what helps.
/// Nothing is linked for them, and nothing is measured.
enum SeasonHelp {
    /// Pages under way that they said help. The commitment's own page is
    /// already the season's.
    static func notes(for season: Season, in notes: [Note]) -> [Note] {
        notes.filter { $0.isUnderway && $0.helps(season) && $0.key != season.pageKey }
    }

    /// Activities they've begun or kept for it.
    static func pages(for season: Season, in pages: [WorkbookPage]) -> [WorkbookPage] {
        pages.filter { $0.helps(season) }
    }

    /// Everything that helped, finished or not, to see beside the declaration.
    static func helped(_ season: Season, in notes: [Note]) -> [Note] {
        notes.filter { $0.isPage && ($0.helps(season) || (!$0.key.isEmpty && $0.key == season.pageKey)) }
    }

    /// The season's declaration, once they said it was true.
    static func reached(_ season: Season, in notes: [Note]) -> [Note] {
        notes.filter { $0.isMilestone && $0.isMilestone(of: season) }.sorted { $0.day > $1.day }
    }

    /// The part of the season something sits under. nil when it's in none of them.
    static func part(of areas: [String], in season: Season) -> String? {
        season.areas.first(where: areas.contains)
    }

    /// Something on a page can help when it shares a part with the season, or
    /// has none yet.
    static func canHelp(_ note: Note, _ season: Season) -> Bool {
        guard note.isUnderway, note.key != season.pageKey || note.key.isEmpty else { return false }
        return note.helps(season) || note.areas.isEmpty || part(of: note.areas, in: season) != nil
    }

    /// The declaration the last season closed without, to bring along.
    static func carried(from seasons: [Season]) -> String {
        seasons.filter { $0.endedAt != nil }
            .max { ($0.endedAt ?? .distantPast) < ($1.endedAt ?? .distantPast) }?
            .lookingOutFor ?? ""
    }
}

/// A page or an activity that can help with a season. It keeps the seasons'
/// keys, one on each line, so an earlier season still knows what helped.
protocol SeasonHelper: AnyObject {
    var helpsRaw: String { get set }
}

extension SeasonHelper {
    func helps(_ season: Season) -> Bool {
        !season.key.isEmpty && helpsRaw.split(separator: "\n").contains { $0 == season.key }
    }

    func setHelps(_ helps: Bool, _ season: Season) {
        guard !season.key.isEmpty, self.helps(season) != helps else { return }
        var keys = helpsRaw.split(separator: "\n").map(String.init)
        if helps { keys.append(season.key) } else { keys.removeAll { $0 == season.key } }
        helpsRaw = keys.joined(separator: "\n")
    }
}

extension Note: SeasonHelper {}
extension WorkbookPage: SeasonHelper {}

extension Note {
    func isMilestone(of season: Season) -> Bool { !season.key.isEmpty && milestoneSeason == season.key }
}
