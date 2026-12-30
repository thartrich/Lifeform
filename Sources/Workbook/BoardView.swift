import SwiftUI

/// The surface a page is worked on. The same view shows a finished page, still.
struct BoardView: View {
    let board: Board
    @Binding var items: [PageItem]
    @Binding var selected: String?
    /// True while a card is held, so the page behind it doesn't scroll.
    @Binding var isHolding: Bool
    var isStill = false

    /// A finished page's board, to look at.
    static func picture(_ board: Board, _ items: [PageItem]) -> BoardView {
        BoardView(board: board, items: .constant(items), selected: .constant(nil), isHolding: .constant(false), isStill: true)
    }

    var body: some View {
        switch board {
        case .piles(let names): PilesBoard(names: names, items: $items, selected: $selected, isStill: isStill)
        case .clearing(let setDown): clearing(setDown)
        case .sizes(let now, let wanted):
            SizesBoard(now: now, wanted: wanted, items: $items, selected: $selected, isStill: isStill)
        case .shrinking: ShrinkingBoard(items: $items, isStill: isStill)
        case .versus: VersusBoard(items: $items, isStill: isStill)
        case .painting(let columns, let rows):
            PaintingBoard(columns: columns, rows: rows, items: $items, selected: $selected, isHolding: $isHolding, isStill: isStill)
        case .rings, .circle, .line: canvas(showing: items)
        }
    }

    // MARK: Placing

    private func canvas(showing shown: [PageItem]) -> some View {
        let colors = CardColors(items)
        return GeometryReader { proxy in
            ZStack {
                BoardBackdrop(board: board, size: proxy.size)
                PinLayout {
                    ForEach(shown) { item in
                        BoardCard(item: item, board: board, size: proxy.size, color: colors.fill(of: item), area: colors.area(of: item), isSelected: selected == item.id, isStill: isStill,
                                  move: { replace($0) }, tap: { tap(item) }, hold: { isHolding = $0 })
                            .layoutValue(key: PinKey.self, value: CGPoint(x: item.x, y: item.y))
                            .zIndex(selected == item.id ? 1 : 0)
                    }
                }
            }
        }
        // The same shape on every device, so a page made on one reads the same on another.
        .aspectRatio(isLine ? 1.15 : 1, contentMode: .fit)
        .frame(maxWidth: isStill ? 380 : 460)
        .frame(maxWidth: .infinity)
        .modifier(SoftFill())
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private var isLine: Bool {
        if case .line = board { true } else { false }
    }

    private func tap(_ item: PageItem) {
        if case .clearing = board {
            selected = nil
            if let move = board.moves(for: item).first { replace(move.item) }
        } else {
            selected = selected == item.id ? nil : item.id
        }
    }

    private func replace(_ item: PageItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index] = item
    }

    // MARK: Setting down

    private func clearing(_ setDown: String) -> some View {
        let down = items.filter { !$0.pile.isEmpty }
        return VStack(alignment: .leading, spacing: 18) {
            canvas(showing: items.filter(\.pile.isEmpty))
            if !down.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text(setDown).eyebrow()
                    WrapLayout(spacing: 8) {
                        ForEach(down) { item in
                            Button { withAnimation(.easeInOut(duration: 0.3)) { tap(item) } } label: { CardFace(text: item.text, look: .setDown, area: AreaStore.shared.area(of: item)) }
                                .buttonStyle(.plain)
                                .disabled(isStill)
                                .accessibilityHint(isStill ? "" : "Picks it back up")
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Cards

/// How a card is drawn.
struct CardFace: View {
    enum Look { case filled, plain, setDown }

    let text: String
    let look: Look
    var isSelected = false
    var color = Theme.teal
    /// Shown as a dot on a card that isn't filled.
    var area: String?

    var body: some View {
        HStack(spacing: 8) {
            if look != .filled, let area { AreaDot(area: area, size: 9) }
            Text(text)
                .font(.lfCallout.weight(.medium))
                .lineLimit(4)
                .multilineTextAlignment(.center)
        }
            .foregroundStyle(foreground)
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(fill, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(border, lineWidth: isSelected ? 2 : 1))
            .contentShape(RoundedRectangle(cornerRadius: 16))
    }

    private var foreground: Color {
        switch look {
        case .filled: .white
        case .plain: Theme.ink
        case .setDown: Theme.ink.opacity(0.6)
        }
    }

    private var fill: Color {
        switch look {
        case .filled: color
        case .plain: Theme.paper
        case .setDown: .clear
        }
    }

    private var border: Color {
        if isSelected { return Theme.ink }
        return look == .filled ? .clear : Theme.line
    }
}

/// A card on the board. Drag it, use the arrow keys, or tap it.
private struct BoardCard: View {
    let item: PageItem
    let board: Board
    let size: CGSize
    let color: Color
    let area: String?
    let isSelected: Bool
    let isStill: Bool
    let move: (PageItem) -> Void
    let tap: () -> Void
    let hold: (Bool) -> Void

    /// Where the card was when this drag began.
    @State private var origin: Origin?
    /// Goes back to false by itself, even when the system ends the drag.
    @GestureState private var isHeld = false

    private struct Origin {
        let touch: CGPoint
        let x: Double
        let y: Double
    }

    var body: some View {
        if isStill {
            face
        } else {
            face
                .scaleEffect(isHeld ? 1.05 : 1)
                .animation(.easeOut(duration: 0.15), value: isHeld)
                .highPriorityGesture(drag)
                .onChange(of: isHeld) { hold(isHeld) }
                .focusable()
                .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
                    nudge(press.key)
                    return .handled
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(board.place(of: item) ?? "")
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction { tap() }
                .accessibilityActions {
                    ForEach(board.moves(for: item)) { choice in
                        Button(choice.title) { move(choice.item) }
                    }
                }
        }
    }

    private var face: some View { CardFace(text: item.text, look: look, isSelected: isSelected, color: color, area: area) }

    /// Teal once it's been placed. Outside the circle it stays plain.
    private var look: CardFace.Look {
        switch board {
        case .clearing: .filled
        case .line: .plain
        case .circle(let inside, _): board.place(of: item) == inside ? .filled : .plain
        case .rings(_, let names): names.isEmpty || item.isPlaced ? .filled : .plain
        case .piles, .sizes, .shrinking, .versus, .painting: .plain
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isHeld) { _, held, _ in held = true }
            .onChanged { value in
                if origin?.touch != value.startLocation {
                    origin = Origin(touch: value.startLocation, x: item.x, y: item.y)
                }
                guard let origin, isDrag(value.translation), size.width > 0, size.height > 0 else { return }
                place(origin.x + Double(value.translation.width / size.width),
                      origin.y + Double(value.translation.height / size.height))
            }
            .onEnded { value in
                origin = nil
                if !isDrag(value.translation) { tap() }
            }
    }

    private func isDrag(_ distance: CGSize) -> Bool { abs(distance.width) + abs(distance.height) > 5 }

    private func nudge(_ key: KeyEquivalent) {
        switch key {
        case .leftArrow: place(item.x - 0.04, item.y)
        case .rightArrow: place(item.x + 0.04, item.y)
        case .upArrow: place(item.x, item.y - 0.04)
        default: place(item.x, item.y + 0.04)
        }
    }

    private func place(_ x: Double, _ y: Double) {
        var moved = item
        moved.x = min(0.97, max(0.03, x))
        moved.y = min(0.97, max(0.03, y))
        moved.isPlaced = true
        move(moved)
    }
}

/// The rings, the circle or the line behind the cards.
private struct BoardBackdrop: View {
    let board: Board
    let size: CGSize

    var body: some View {
        ZStack {
            switch board {
            case .rings(let center, let names):
                if names.isEmpty {
                    ring(0.94)
                    ring(0.68)
                    ring(0.42)
                    Circle()
                        .fill(Theme.tealLabel.opacity(0.14))
                        .frame(width: size.width * 0.24, height: size.width * 0.24)
                    Text(center)
                        .font(.lfCaption.weight(.semibold))
                        .multilineTextAlignment(.center)
                } else {
                    ForEach(Board.ringEnds, id: \.self) { ring($0) }
                    ForEach(Array(names.enumerated()), id: \.offset) { index, name in
                        label(name).offset(y: ringLabel(index))
                    }
                }
            case .circle(let inside, let outside):
                Circle()
                    .fill(Theme.tealLabel.opacity(0.1))
                    .frame(width: size.width * Board.circleEnd, height: size.width * Board.circleEnd)
                ring(Board.circleEnd)
                label(inside).offset(y: -size.width * (Board.circleEnd / 2 - 0.05))
                label(outside).offset(y: -size.width * 0.46)
            case .line(let from, let to):
                Capsule().fill(Theme.line).frame(width: size.width * 0.9, height: 3)
                HStack {
                    label(from)
                    Spacer()
                    label(to)
                }
                .padding(.horizontal, 14)
                .frame(width: size.width)
                .offset(y: size.height * 0.46)
            case .piles, .clearing, .sizes, .shrinking, .versus, .painting:
                EmptyView()
            }
        }
        .frame(width: size.width, height: size.height)
        .accessibilityHidden(true)
    }

    private func ring(_ end: Double) -> some View {
        Circle()
            .stroke(Theme.line, lineWidth: 1.5)
            .frame(width: size.width * end, height: size.width * end)
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.lfCaption).foregroundStyle(.secondary)
    }

    /// The first name sits in the middle, the others just inside their ring.
    private func ringLabel(_ index: Int) -> CGFloat {
        guard index > 0 else { return 0 }
        let end = index < Board.ringEnds.count ? Board.ringEnds[index] : 0.95
        return -size.width * (end / 2 - 0.04)
    }
}

// MARK: - Piles

/// Cards in piles. Drag one across, or tap it and then tap where it goes.
private struct PilesBoard: View {
    let names: [String]
    @Binding var items: [PageItem]
    @Binding var selected: String?
    let isStill: Bool

    @State private var target: String?

    private var loose: [PageItem] { items.filter { !names.contains($0.pile) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !loose.isEmpty {
                WrapLayout(spacing: 8) {
                    ForEach(loose) { card($0) }
                }
            }
            #if os(macOS)
            HStack(alignment: .top, spacing: 10) { piles }
                .fixedSize(horizontal: false, vertical: true)
            #else
            VStack(spacing: 10) { piles }
            #endif
        }
        .animation(.easeInOut(duration: 0.25), value: items)
    }

    private var piles: some View {
        ForEach(names, id: \.self) { pile($0) }
    }

    private func pile(_ name: String) -> some View {
        let here = items.filter { $0.pile == name }
        return VStack(alignment: .leading, spacing: 10) {
            Text(name).font(.lfBodyMedium)
            WrapLayout(spacing: 8) {
                ForEach(here) { card($0) }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: isStill ? 60 : 96, maxHeight: .infinity, alignment: .topLeading)
        .modifier(SoftFill())
        .overlay(RoundedRectangle(cornerRadius: 18)
            .strokeBorder(isReady(name) ? Theme.tealLabel : Color.clear, lineWidth: 1.5))
        .contentShape(RoundedRectangle(cornerRadius: 18))
        .onTapGesture {
            if let selected { move(selected, to: name) }
        }
        .dropDestination(for: String.self) { ids, _ in
            guard !isStill, let id = ids.first else { return false }
            return move(id, to: name)
        } isTargeted: { over in
            if over { target = name } else if target == name { target = nil }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
    }

    /// Outlined while a card is over it, or waiting to be put somewhere.
    private func isReady(_ name: String) -> Bool {
        guard !isStill else { return false }
        if target == name { return true }
        guard let selected, let item = items.first(where: { $0.id == selected }) else { return false }
        return item.pile != name
    }

    @ViewBuilder
    private func card(_ item: PageItem) -> some View {
        if isStill {
            CardFace(text: item.text, look: .plain, area: AreaStore.shared.area(of: item))
        } else {
            // A tap rather than a button, because a button on the Mac can't be dragged.
            CardFace(text: item.text, look: .plain, isSelected: selected == item.id, area: AreaStore.shared.area(of: item))
                .onTapGesture { select(item) }
                .draggable(item.id)
                .focusable()
                .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
                    step(item, by: press.key == .leftArrow || press.key == .upArrow ? -1 : 1)
                    return .handled
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(selected == item.id ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction { select(item) }
                .accessibilityActions {
                    ForEach(Board.piles(names).moves(for: item)) { choice in
                        Button(choice.title) { move(item.id, to: choice.item.pile) }
                    }
                }
        }
    }

    private func select(_ item: PageItem) { selected = selected == item.id ? nil : item.id }

    /// The arrow keys carry a card from pile to pile.
    private func step(_ item: PageItem, by count: Int) {
        let now = names.firstIndex(of: item.pile) ?? (count > 0 ? -1 : names.count)
        if names.indices.contains(now + count) { move(item.id, to: names[now + count]) }
    }

    @discardableResult
    private func move(_ id: String, to pile: String) -> Bool {
        guard !isStill, let index = items.firstIndex(where: { $0.id == id }) else { return false }
        items[index].pile = pile
        items[index].isPlaced = true
        selected = nil
        return true
    }
}

// MARK: - Layout

private struct PinKey: LayoutValueKey {
    static let defaultValue = CGPoint(x: 0.5, y: 0.5)
}

/// Puts each card at its place on the board and keeps all of it in view.
private struct PinLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let widest = ProposedViewSize(width: min(170, bounds.width * 0.38), height: nil)
        for subview in subviews {
            let size = subview.sizeThatFits(widest)
            let pin = subview[PinKey.self]
            let x = inside(bounds.width * pin.x, half: size.width / 2, length: bounds.width)
            let y = inside(bounds.height * pin.y, half: size.height / 2, length: bounds.height)
            subview.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + y), anchor: .center, proposal: widest)
        }
    }

    private func inside(_ value: CGFloat, half: CGFloat, length: CGFloat) -> CGFloat {
        let edge = half + 4
        guard length > edge * 2 else { return length / 2 }
        return min(length - edge, max(edge, value))
    }
}
