import Foundation

/// Words broken into lines at the largest size that fits. The card is a fixed
/// size and people's words aren't, so everything on it is measured first.
struct CardFit: Equatable {
    var lines: [String] = []
    var size: CGFloat = 0

    static let none = CardFit()

    /// `measure` gives a word's width at 100 points.
    init(_ words: String, sizes: ClosedRange<CGFloat>, lineHeight: CGFloat, width: CGFloat, height: CGFloat, lines most: Int,
         measure: (String) -> CGFloat) {
        let words = words.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return }
        let widths = words.map(measure), space = measure(" ")
        var size = sizes.upperBound
        while true {
            let room = width * 100 / size
            let count = Self.wrap(widths, space, room).count
            let fits = widths.max()! <= room && count <= most && CGFloat(count) * size * lineHeight <= height
            // Nothing is ever cut off. Past the smallest size, it takes more lines.
            if fits || (size <= sizes.lowerBound && widths.max()! <= room) || size <= 12 { break }
            size -= 2
        }
        self.size = size
        // As narrow as it goes without another line, so the lines come out even.
        var room = width * 100 / size
        let count = Self.wrap(widths, space, room).count
        while room > widths.max()! + 10, Self.wrap(widths, space, room - 10).count == count { room -= 10 }
        lines = Self.wrap(widths, space, room).map { words[$0].joined(separator: " ") }
    }

    private init() {}

    private static func wrap(_ widths: [CGFloat], _ space: CGFloat, _ room: CGFloat) -> [Range<Int>] {
        var lines: [Range<Int>] = [], start = 0, used: CGFloat = 0
        for (i, width) in widths.enumerated() {
            if i > start, used + space + width > room {
                lines.append(start..<i)
                start = i
                used = width
            } else {
                used += (i > start ? space : 0) + width
            }
        }
        return lines + [start..<widths.count]
    }
}
