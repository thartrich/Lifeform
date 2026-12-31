import SwiftUI

extension AreaStore {
    /// The area these words name, by what it's called now or was called first.
    func area(named words: String) -> String? {
        let words = words.trimmed
        func isIt(_ name: String) -> Bool { name.localizedCaseInsensitiveCompare(words) == .orderedSame }
        return every.first { isIt(name(of: $0)) } ?? every.first { isIt($0) }
    }

    /// The area a card stands for. One that began as an area stays that area
    /// when it's reworded, unless the new words name another.
    func area(of item: PageItem) -> String? {
        if let named = area(named: item.text) { return named }
        let start = "area "
        guard item.id.hasPrefix(start) else { return nil }
        return String(item.id.dropFirst(start.count))
    }
}

/// The colors of a board's cards. A life area always has its own. Anything
/// else takes a color no area has, so a color never says the wrong thing.
struct CardColors {
    private let colors: [String: AreaColor]
    private let areas: [String: String]

    /// `colorsAll` gives every card a color. Otherwise only cards on a board
    /// of life areas have one, and the rest stay as they were.
    init(_ items: [PageItem], colorsAll: Bool = false) {
        let store = AreaStore.shared
        let isOfAreas = items.contains { $0.id.hasPrefix("area ") }
        var colors: [String: AreaColor] = [:]
        var areas: [String: String] = [:]
        var others = 0
        for item in items {
            if let area = store.area(of: item) {
                colors[item.id] = Theme.area(area)
                areas[item.id] = area
            } else if isOfAreas || colorsAll {
                colors[item.id] = Theme.other(others)
                others += 1
            }
        }
        self.colors = colors
        self.areas = areas
    }

    func area(of item: PageItem) -> String? { areas[item.id] }
    func fill(of item: PageItem) -> Color { (colors[item.id] ?? .teal).fill }
    func label(of item: PageItem) -> Color { (colors[item.id] ?? .teal).label }
}

/// Someone's words, with the dot of the area when that's what they name.
struct AreaWords: View {
    let words: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            if let area = AreaStore.shared.area(named: words) { AreaDot(area: area) }
            Text(words)
        }
    }
}
