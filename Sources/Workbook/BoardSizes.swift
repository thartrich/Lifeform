import Foundation

/// How cards on a sizes board share the room. `x` is a card's weight as things
/// are and `y` its weight as the person would like it.
extension Board {
    /// Each card's part of the whole, adding up to 1.
    static func shares(_ items: [PageItem], wanted: Bool) -> [Double] {
        let weights = items.map { max(0.01, wanted ? $0.y : $0.x) }
        let total = weights.reduce(0, +)
        return weights.map { $0 / total }
    }

    /// Gives one card more or less room. Until there's a picture of what's
    /// wanted, it follows the picture of now.
    static func resize(_ id: String, by factor: Double, wanted: Bool, in items: [PageItem]) -> [PageItem] {
        guard let index = items.firstIndex(where: { $0.id == id }), items.count > 1 else { return items }
        var shares = shares(items, wanted: wanted)
        let others = 1 - shares[index]
        let floor = 0.04
        let most = 1 - floor * Double(items.count - 1)
        let grown = min(most, max(floor, shares[index] * factor))
        for other in shares.indices where other != index {
            shares[other] = max(floor, shares[other] * (1 - grown) / max(others, 0.01))
        }
        shares[index] = grown
        let hasWanted = items.contains(where: \.isPlaced)
        return items.enumerated().map { place, item in
            var item = item
            if wanted {
                if !hasWanted { item.isPlaced = true }
                item.y = shares[place]
            } else {
                item.x = shares[place]
                if !hasWanted { item.y = shares[place] }
            }
            return item
        }
    }

    /// A card added later begins with a fair share of the room.
    static func makeRoom(for item: PageItem, in items: [PageItem]) -> PageItem {
        guard !items.isEmpty else { return item }
        var item = item
        item.x = items.map(\.x).reduce(0, +) / Double(items.count)
        item.y = items.map(\.y).reduce(0, +) / Double(items.count)
        item.isPlaced = items.contains(where: \.isPlaced)
        return item
    }

    static func sizeReading(_ items: [PageItem]) -> BoardReading? {
        guard items.contains(where: \.isPlaced) else { return nil }
        let now = shares(items, wanted: false)
        let wanted = shares(items, wanted: true)
        var more: [String] = []
        var less: [String] = []
        for index in items.indices {
            if wanted[index] - now[index] > 0.015 { more.append(items[index].text) }
            if now[index] - wanted[index] > 0.015 { less.append(items[index].text) }
        }
        guard !more.isEmpty, !less.isEmpty else { return nil }
        return BoardReading(note: "More room for " + more.joined(separator: ", "),
                            words: "Taken from " + less.joined(separator: ", "))
    }

    struct Bubble: Equatable {
        var x: Double
        var y: Double
        var radius: Double
    }

    /// Circles as large as each share, near each other without covering, on a
    /// board one unit across.
    static func bubbles(_ shares: [Double]) -> [Bubble] {
        let count = shares.count
        guard count > 1 else { return shares.map { _ in Bubble(x: 0.5, y: 0.5, radius: 0.3) } }
        // Two can only sit in a row, so they're a little smaller.
        let size = count == 2 ? 0.34 : 0.38
        var bubbles: [Bubble] = []
        for (index, share) in shares.enumerated() {
            let angle = Double(index) / Double(count) * 2 * Double.pi - Double.pi / 2
            bubbles.append(Bubble(x: 0.5 + 0.28 * cos(angle), y: 0.5 + 0.28 * sin(angle), radius: size * share.squareRoot()))
        }
        for _ in 0..<160 {
            for one in 0..<count {
                bubbles[one].x += (0.5 - bubbles[one].x) * 0.02
                bubbles[one].y += (0.5 - bubbles[one].y) * 0.02
                for two in 0..<count where two > one { part(&bubbles, one, two) }
            }
            for index in 0..<count {
                let edge = bubbles[index].radius + 0.01
                bubbles[index].x = min(1 - edge, max(edge, bubbles[index].x))
                bubbles[index].y = min(1 - edge, max(edge, bubbles[index].y))
            }
        }
        return bubbles
    }

    private static func part(_ bubbles: inout [Bubble], _ one: Int, _ two: Int) {
        let dx = bubbles[two].x - bubbles[one].x
        let dy = bubbles[two].y - bubbles[one].y
        let apart = max(0.0001, (dx * dx + dy * dy).squareRoot())
        let overlap = bubbles[one].radius + bubbles[two].radius + 0.012 - apart
        guard overlap > 0 else { return }
        let push = overlap / 2 / apart
        bubbles[one].x -= dx * push
        bubbles[one].y -= dy * push
        bubbles[two].x += dx * push
        bubbles[two].y += dy * push
    }

    // MARK: Painting

    /// The hours a card has been painted on, kept in its pile.
    static func cells(of item: PageItem) -> [Int] {
        item.pile.split(separator: ",").compactMap { Int($0) }
    }

    /// Paints one hour with a card, or clears it. An hour holds one card.
    static func paint(_ cell: Int, with id: String?, in items: [PageItem]) -> [PageItem] {
        items.map { item in
            var cells = cells(of: item).filter { $0 != cell }
            if item.id == id { cells.append(cell) }
            var item = item
            item.pile = cells.sorted().map(String.init).joined(separator: ",")
            item.isPlaced = !cells.isEmpty
            return item
        }
    }
}
