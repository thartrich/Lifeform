import Foundation

/// The ways a page is worked by hand. Each one is a surface for cards, and
/// every activity uses one of them.
enum Board: Hashable {
    /// Nearer or further from the middle. Rings can have names.
    case rings(center: String, names: [String])
    /// Inside or outside one circle.
    case circle(inside: String, outside: String)
    /// Along a line between two ends.
    case line(from: String, to: String)
    /// Into piles, by name.
    case piles([String])
    /// Set down until there's room.
    case clearing(setDown: String)
    /// Bigger or smaller, as it is and then as it could be. When one grows,
    /// the others make room.
    case sizes(now: String, wanted: String)
    /// One idea, made smaller a card at a time.
    case shrinking
    /// Two held up at a time, until one is left.
    case versus
    /// Parts of a day, painted with cards.
    case painting(columns: [String], rows: [String])

    /// How it's worked, in a few words.
    var move: String {
        switch self {
        case .rings, .circle: "Place it"
        case .line: "Lay it along a line"
        case .piles: "Sort the cards"
        case .clearing: "Set things down"
        case .sizes: "Change its size"
        case .shrinking: "Make it smaller"
        case .versus: "Hold two up"
        case .painting: "Paint your time"
        }
    }

    var hint: String {
        switch self {
        case .rings: "Drag a card nearer or further. Tap one to change it."
        case .circle: "Drag a card inside or outside the circle. Tap one to change it."
        case .line: "Drag a card toward either end. Tap one to change it."
        case .piles: "Drag a card to a pile, or tap it and then tap a pile."
        case .clearing: "Tap what isn't for this season. Tap it again to pick it back up."
        case .sizes: "Tap one to give it more room. The others make space."
        case .shrinking: "Slide to the one you could do this week."
        case .versus: "Tap the one to keep. The other waits below."
        case .painting: "Tap a card, then tap or drag across the hours."
        }
    }

    /// The named places a card can be.
    var places: [String] {
        switch self {
        case .rings(_, let names): names
        case .circle(let inside, let outside): [inside, outside]
        case .line(let from, let to): [from, to]
        case .piles(let names): names
        case .clearing(let setDown): [setDown]
        case .sizes, .shrinking, .versus, .painting: []
        }
    }

    /// True when a tap on the board does something other than choose a card to
    /// change, so cards are changed from a menu.
    var tapActs: Bool {
        switch self {
        case .clearing, .shrinking, .versus: true
        default: false
        }
    }

    /// Where each named ring ends, from 0 in the middle to 1 at the edge.
    static let ringEnds: [Double] = [0.30, 0.56, 0.80]
    static let circleEnd: Double = 0.54

    /// How far a card is from the middle.
    static func reach(_ item: PageItem) -> Double {
        let x = item.x - 0.5
        let y = item.y - 0.5
        return (x * x + y * y).squareRoot() * 2
    }

    /// The named place a card is in, or nil when it isn't in one.
    func place(of item: PageItem) -> String? {
        switch self {
        case .rings(_, let names):
            guard item.isPlaced, !names.isEmpty else { return nil }
            let reach = Board.reach(item)
            let ring = Board.ringEnds.firstIndex { reach < $0 } ?? Board.ringEnds.count
            return names[min(ring, names.count - 1)]
        case .circle(let inside, let outside):
            guard item.isPlaced else { return nil }
            return Board.reach(item) < Board.circleEnd ? inside : outside
        case .line(let from, let to):
            guard item.isPlaced else { return nil }
            if item.x < 0.4 { return from }
            return item.x > 0.6 ? to : nil
        case .piles, .clearing:
            return item.pile.isEmpty ? nil : item.pile
        case .sizes, .shrinking, .versus, .painting:
            return nil
        }
    }

    /// Every move that can be made from a menu, for when dragging isn't easy.
    func moves(for item: PageItem) -> [BoardMove] {
        switch self {
        case .rings(_, let names) where names.isEmpty:
            let reach = Board.reach(item)
            return [BoardMove(title: "Closer", item: Board.at(item, reach: max(0.12, reach - 0.2))),
                    BoardMove(title: "Further", item: Board.at(item, reach: min(0.95, reach + 0.2)))]
        case .rings(_, let names):
            let middles: [Double] = [0.16, 0.43, 0.68, 0.94]
            return zip(names, middles).map { BoardMove(title: $0, item: Board.at(item, reach: $1)) }
        case .circle(let inside, let outside):
            return [BoardMove(title: inside, item: Board.at(item, reach: 0.3)),
                    BoardMove(title: outside, item: Board.at(item, reach: 0.95))]
        case .line(let from, let to):
            return [BoardMove(title: "Toward “\(from)”", item: Board.along(item, to: item.x - 0.2)),
                    BoardMove(title: "Toward “\(to)”", item: Board.along(item, to: item.x + 0.2))]
        case .piles(let names):
            return names.filter { $0 != item.pile }.map { BoardMove(title: $0, item: Board.into($0, item)) }
        case .clearing(let setDown):
            return item.pile.isEmpty
                ? [BoardMove(title: "Set it down", item: Board.into(setDown, item))]
                : [BoardMove(title: "Pick it back up", item: Board.into("", item))]
        case .sizes, .shrinking, .versus, .painting:
            return []
        }
    }

    /// Where the next card appears, so new cards don't cover each other.
    func newItem(_ text: String, count: Int) -> PageItem {
        let spots: [CGPoint] = switch self {
        case .rings, .circle:
            [CGPoint(x: 0.25, y: 0.94), CGPoint(x: 0.75, y: 0.94), CGPoint(x: 0.25, y: 0.06),
             CGPoint(x: 0.75, y: 0.06), CGPoint(x: 0.5, y: 0.8), CGPoint(x: 0.5, y: 0.2)]
        case .line:
            [CGPoint(x: 0.5, y: 0.2), CGPoint(x: 0.5, y: 0.78), CGPoint(x: 0.5, y: 0.36),
             CGPoint(x: 0.5, y: 0.62), CGPoint(x: 0.5, y: 0.07)]
        case .sizes:
            [CGPoint(x: 1, y: 1)]
        case .piles, .clearing, .shrinking, .versus, .painting:
            [CGPoint(x: 0.5, y: 0.46), CGPoint(x: 0.2, y: 0.2), CGPoint(x: 0.8, y: 0.22), CGPoint(x: 0.2, y: 0.74),
             CGPoint(x: 0.8, y: 0.76), CGPoint(x: 0.5, y: 0.1), CGPoint(x: 0.5, y: 0.9), CGPoint(x: 0.18, y: 0.47),
             CGPoint(x: 0.82, y: 0.49)]
        }
        let spot = spots[count % spots.count]
        return PageItem(text: text, x: Double(spot.x), y: Double(spot.y))
    }

    /// What the board shows, said back in the person's own words.
    func reading(_ items: [PageItem]) -> BoardReading? {
        let placed = items.filter(\.isPlaced)
        switch self {
        case .rings(_, let names):
            guard names.isEmpty, let furthest = placed.max(by: { Board.reach($0) < Board.reach($1) }) else { return nil }
            return BoardReading(note: "Furthest out", words: furthest.text)
        case .circle(_, let outside):
            let left = placed.filter { place(of: $0) == outside }.map(\.text)
            return left.isEmpty ? nil : BoardReading(note: outside, words: left.joined(separator: "\n"))
        case .line(let from, let to):
            guard let first = placed.min(by: { $0.x < $1.x }), let last = placed.max(by: { $0.x < $1.x }),
                  place(of: first) == from, place(of: last) == to else { return nil }
            return BoardReading(note: "At each end", words: "\(from): \(first.text)\n\(to): \(last.text)")
        case .piles:
            return nil
        case .clearing(let setDown):
            let down = items.filter { !$0.pile.isEmpty }.map(\.text)
            return down.isEmpty ? nil : BoardReading(note: setDown, words: down.joined(separator: "\n"))
        case .sizes:
            return Board.sizeReading(items)
        case .shrinking:
            return placed.first.map { BoardReading(note: "Small enough for this week", words: $0.text) }
        case .versus:
            let left = items.filter(\.pile.isEmpty)
            guard items.count > 1, left.count == 1 else { return nil }
            return BoardReading(note: "The one you kept", words: left[0].text)
        case .painting:
            return nil
        }
    }

    private static func at(_ item: PageItem, reach: Double) -> PageItem {
        var moved = item
        let angle = atan2(item.y - 0.5, item.x - 0.5)
        moved.x = 0.5 + cos(angle) * reach / 2
        moved.y = 0.5 + sin(angle) * reach / 2
        moved.isPlaced = true
        return moved
    }

    private static func along(_ item: PageItem, to x: Double) -> PageItem {
        var moved = item
        moved.x = min(0.97, max(0.03, x))
        moved.isPlaced = true
        return moved
    }

    private static func into(_ pile: String, _ item: PageItem) -> PageItem {
        var moved = item
        moved.pile = pile
        moved.isPlaced = !pile.isEmpty
        return moved
    }
}

/// One move from a menu, and the card as it would be after it.
struct BoardMove: Identifiable {
    let title: String
    let item: PageItem

    var id: String { title }
}

struct BoardReading {
    let note: String
    let words: String
}
