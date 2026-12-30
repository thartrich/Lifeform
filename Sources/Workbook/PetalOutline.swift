import Foundation

/// The outline of one petal, as arcs joined by straight lines. The middle is
/// (0, 0) and the wheel's edge is 1 away from it.
///
/// At `level` 0 it's a circle around the petal's symbol, and at 1 it reaches
/// the edge. That's how the circles open into a wheel, and how far a petal
/// is filled.
struct PetalOutline {
    struct Arc {
        let x: Double
        let y: Double
        let radius: Double
        let start: Double
        let sweep: Double
    }

    /// The space between two petals.
    private static let gap = 0.032
    private static let tip = 0.20
    private static let corner = 0.095

    /// Which way it points. The first points up, and they go clockwise.
    let angle: Double
    /// Half its width. Fewer than five keep the width of five.
    let half: Double
    /// Where its symbol sits, and the size of the circle around it.
    let heart: Double
    let heartRadius: Double

    init(index: Int, count: Int) {
        angle = Double(index) / Double(max(count, 1)) * 2 * .pi - .pi / 2
        half = .pi / Double(max(count, 5))
        let side = Self.gap / 2
        let natural = (Self.tip - side) / (1 - sin(half)) * sin(half) - side
        heartRadius = min(0.17, natural)
        heart = (heartRadius + side) / sin(half)
    }

    /// How far out it reaches at a level.
    func reach(_ level: Double) -> Double {
        let start = heart + heartRadius
        return start + (1 - start) * min(1, max(0, level))
    }

    /// Halfway between the symbol's circle and the edge, for the name.
    var nameDistance: Double { (heart + heartRadius + 1) / 2 + 0.01 }
    var nameWidth: Double { 2 * (nameDistance * sin(half) - Self.gap / 2) * 0.9 }

    func arcs(_ level: Double) -> [Arc] {
        let side = Self.gap / 2
        let edge = reach(level)
        // The largest corner that still touches both sides and the edge.
        let most = (edge * sin(half) - side) / (1 + sin(half))
        // A full circle at first, then the petal's own corners.
        let circle = max(0, 1 - level / 0.4)
        let round = min(most, Self.corner + max(0, most - Self.corner) * circle)
        let turn = max(0, half - asin(min(1, (side + round) / (edge - round))))
        let square = half + .pi / 2

        func arc(_ distance: Double, _ direction: Double, _ radius: Double, from start: Double, sweep: Double) -> Arc {
            Arc(x: distance * cos(angle + direction), y: distance * sin(angle + direction),
                radius: radius, start: angle + start, sweep: sweep)
        }
        return [
            arc(heart, 0, heartRadius, from: square, sweep: 2 * .pi - 2 * square),
            arc(edge - round, -turn, round, from: -square, sweep: square - turn),
            arc(0, 0, edge, from: -turn, sweep: 2 * turn),
            arc(edge - round, turn, round, from: turn, sweep: square - turn),
        ]
    }
}
