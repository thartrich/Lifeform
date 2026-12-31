import Foundation
import Observation
import SwiftData

/// How close each part of a life feels to the life someone wants, where they
/// last put it. The wheel on My designed life and the board in Where I stand
/// both show this, and moving either one moves the other.
///
/// It's a place, not a score: Lifeform never works it out, counts it or
/// remarks on it.
@Observable
final class LifePlaces {
    static var shared: LifePlaces { Keeping.pick(own) { LifePlaces(in: Keeping.defaults) } }
    private static let own = LifePlaces(in: .standard)

    private static let key = "lifePlaces"
    /// The board's nearest and furthest, as `Board.moves` uses them.
    private static let nearest = 0.12
    private static let furthest = 0.95

    /// How far each area is from the middle of the board. Only placed ones.
    private var reaches: [String: Double]

    private let defaults: UserDefaults

    private init(in defaults: UserDefaults) {
        self.defaults = defaults
        reaches = defaults.dictionary(forKey: Self.key) as? [String: Double] ?? [:]
    }

    /// 1 is close and 0 is far. nil when they haven't placed it.
    func closeness(of area: String) -> Double? {
        reaches[area].map { min(1, max(0, (Self.furthest - $0) / (Self.furthest - Self.nearest))) }
    }

    /// nil leaves it open.
    func set(_ closeness: Double?, for area: String) {
        reaches[area] = closeness.map { Self.furthest - $0 * (Self.furthest - Self.nearest) }
        save()
    }

    /// In words, for anyone who can't see the wheel.
    func words(for area: String) -> String {
        guard let closeness = closeness(of: area) else { return "Not placed yet" }
        if closeness > 0.66 { return "Close to the life you want" }
        return closeness > 0.33 ? "Between near and far" : "Far from the life you want"
    }

    // MARK: Where I stand

    /// The board's cards, moved to where the wheel has them.
    func placing(_ items: [PageItem]) -> [PageItem] {
        items.map { item in
            guard let area = AreaStore.shared.area(of: item) else { return item }
            guard let reach = reaches[area] else {
                var open = item
                open.isPlaced = false
                return open
            }
            if item.isPlaced, abs(Board.reach(item) - reach) < 0.001 { return item }
            return Board.at(item, reach: reach)
        }
    }

    /// Follows the cards they moved, and leaves every other area alone.
    func follow(_ items: [PageItem], from before: [PageItem]) {
        var changed = false
        for item in items where item.isPlaced {
            guard let area = AreaStore.shared.area(of: item) else { continue }
            let reach = Board.reach(item)
            if let old = before.first(where: { $0.id == item.id }), old.isPlaced,
               abs(Board.reach(old) - reach) < 0.001 { continue }
            reaches[area] = reach
            changed = true
        }
        if changed { save() }
    }

    /// Once, so what they placed before there was a wheel is on it.
    @MainActor
    func begin(with context: ModelContext) {
        guard defaults.object(forKey: Self.key) == nil else { return }
        let all = (try? context.fetch(FetchDescriptor<WorkbookPage>(sortBy: [SortDescriptor(\.startedAt, order: .reverse)]))) ?? []
        for page in all where page.activityRaw == Activity.whereIStand.id {
            for item in page.items where item.isPlaced {
                guard let area = AreaStore.shared.area(of: item), reaches[area] == nil else { continue }
                reaches[area] = Board.reach(item)
            }
        }
        save()
    }

    private func save() { defaults.set(reaches, forKey: Self.key) }
}
