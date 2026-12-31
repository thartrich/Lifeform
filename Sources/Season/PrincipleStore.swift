import Foundation
import Observation
import SwiftUI

/// The person's own principles, kept on this device. A new person begins with
/// none and writes their own.
///
/// `principles.json` holds Tyler's set. It fills the list only when Lifeform
/// already ran on this device before people could write their own, or when a
/// debug build is run from Xcode. A released copy never shows it to anyone new.
@Observable
final class PrincipleStore {
    static var shared: PrincipleStore { Keeping.pick(own) { PrincipleStore(in: Keeping.defaults) } }
    private static let own = PrincipleStore(in: .standard)

    private static let key = "editedPrinciples"

    private static let iconsKey = "principleIcons"

    private(set) var all: [Principle]
    /// The symbols people picked themselves, by principle. These never change
    /// on their own. Every other principle gets the closest match.
    private(set) var pickedIcons: [String: String]
    private let isSaved: Bool
    private let defaults: UserDefaults

    /// An empty list that is never written to this device, for trying the
    /// welcome as a new person.
    static func temporary() -> PrincipleStore { PrincipleStore(in: .standard, isSaved: false) }

    private init(in defaults: UserDefaults, isSaved: Bool = true) {
        self.defaults = defaults
        self.isSaved = isSaved
        guard isSaved else {
            pickedIcons = [:]
            all = []
            return
        }
        pickedIcons = defaults.dictionary(forKey: Self.iconsKey) as? [String: String] ?? [:]
        if let data = defaults.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode([Principle].self, from: data) {
            all = saved
            return
        }
        all = Self.isTylersCopy ? Principles.shared.all : []
        // Written down right away, so this is decided only once.
        if let data = try? JSONEncoder().encode(all) {
            defaults.set(data, forKey: Self.key)
        }
    }

    private static var isTylersCopy: Bool {
        #if DEBUG
        !Keeping.isFullView
        #else
        // Settings that only earlier versions, or a finished first run, leave behind.
        ["onboarded", "lastCompletedDay", "loginItemConfigured"]
            .contains { UserDefaults.standard.object(forKey: $0) != nil }
        #endif
    }

    func principle(id: String) -> Principle? { all.first { $0.id == id } }

    /// Adds a new principle, or replaces the one with the same id.
    func save(_ principle: Principle) {
        var next = all
        if let index = next.firstIndex(where: { $0.id == principle.id }) {
            next[index] = principle
        } else {
            next.append(principle)
        }
        store(next)
    }

    func remove(id: String) {
        store(all.filter { $0.id != id })
        pickIcon(nil, for: id)
    }

    /// Keeps the person's symbol, or goes back to matching when it's nil.
    func pickIcon(_ symbol: String?, for id: String) {
        guard pickedIcons[id] != symbol else { return }
        pickedIcons[id] = symbol
        if isSaved { defaults.set(pickedIcons, forKey: Self.iconsKey) }
    }

    /// A symbol for every principle. Matches avoid repeating one that's taken.
    var icons: [String: String] {
        var result = pickedIcons
        var taken = Set(pickedIcons.values)
        for principle in all where result[principle.id] == nil {
            let symbol = Self.match(principle.title, principle.line, avoiding: taken)
            result[principle.id] = symbol
            taken.insert(symbol)
        }
        return result
    }

    /// The match for words still being written.
    func suggestedIcon(for id: String?, title: String, line: String) -> String {
        Self.match(title, line, avoiding: Set(icons.filter { $0.key != id }.values))
    }

    private static func match(_ title: String, _ line: String, avoiding taken: Set<String>) -> String {
        let ranked = SymbolMatcher.ranked(title: title, line: line)
        return ranked.first { !taken.contains($0) } ?? ranked.first ?? SymbolMatcher.fallback
    }

    /// Moves a principle one place up (-1) or down (+1).
    func move(id: String, by offset: Int) {
        guard let from = all.firstIndex(where: { $0.id == id }) else { return }
        let to = from + offset
        guard all.indices.contains(to) else { return }
        var next = all
        next.swapAt(from, to)
        store(next)
    }

    private func store(_ principles: [Principle]) {
        all = principles.enumerated().map { index, p in
            Principle(id: p.id, number: index + 1, title: p.title, line: p.line, note: p.note, questions: p.questions)
        }
        guard isSaved else { return }
        if let data = try? JSONEncoder().encode(all) {
            defaults.set(data, forKey: Self.key)
        }
    }

    /// The principles and questions for one practice. The set rotates so each
    /// principle comes up equally often, with a different question each time.
    func steps(for date: Date, count: Int) -> [PracticeStep] {
        let total = all.count
        guard total > 0 else { return [] }
        let perDay = max(1, min(count, total))
        let day = Principles.dayNumber(for: date)
        return (0..<perDay).map { i in
            let slot = day * perDay + i
            let principle = all[slot % total]
            let round = slot / total
            let question = principle.questions.isEmpty
                ? "What comes up for you?"
                : principle.questions[round % principle.questions.count]
            return PracticeStep(principle: principle, question: question)
        }
    }
}

private struct PrincipleStoreKey: EnvironmentKey {
    static var defaultValue: PrincipleStore { .shared }
}

extension EnvironmentValues {
    /// The principles a screen reads and writes. The person's own, except while
    /// trying the welcome as a new person.
    var principleStore: PrincipleStore {
        get { self[PrincipleStoreKey.self] }
        set { self[PrincipleStoreKey.self] = newValue }
    }
}
