import SwiftUI

// MARK: - Sizes

/// Circles that share one space. Tap one to grow it; the others make room.
struct SizesBoard: View {
    let now: String
    let wanted: String
    @Binding var items: [PageItem]
    @Binding var selected: String?
    let isStill: Bool

    @State private var showsWanted: Bool

    init(now: String, wanted: String, items: Binding<[PageItem]>, selected: Binding<String?>, isStill: Bool) {
        self.now = now
        self.wanted = wanted
        self.isStill = isStill
        _items = items
        _selected = selected
        // A finished page opens on what they'd like, if they drew it.
        _showsWanted = State(initialValue: items.wrappedValue.contains(where: \.isPlaced))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("Picture", selection: $showsWanted) {
                Text(now).tag(false)
                Text(wanted).tag(true)
            }
            .pickerStyle(.segmented)
            .buttonBorderShape(.capsule)
            .tint(Theme.teal)
            .labelsHidden()
            canvas
            if !isStill, let item = items.first(where: { $0.id == selected }) {
                Stepper {
                    HStack(spacing: 10) {
                        Circle().fill(CardColors(items).label(of: item)).frame(width: 11, height: 11).accessibilityHidden(true)
                        Text(item.text)
                    }
                } onIncrement: { resize(item, 1.2) } onDecrement: { resize(item, 1 / 1.2) }
                    .font(.lfBodyMedium)
                    .accessibilityHint("Gives it more or less room")
            }
        }
    }

    private var canvas: some View {
        let bubbles = Board.bubbles(Board.shares(items, wanted: showsWanted))
        return GeometryReader { proxy in
            ZStack {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    circle(item, bubbles[index], side: proxy.size.width)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: isStill ? 380 : 440)
        .frame(maxWidth: .infinity)
        .modifier(SoftFill())
        .animation(.easeInOut(duration: 0.35), value: bubbles)
    }

    private func circle(_ item: PageItem, _ bubble: Board.Bubble, side: CGFloat) -> some View {
        let width = CGFloat(bubble.radius * 2) * side
        return Button {
            selected = item.id
            resize(item, 1.2)
        } label: {
            Text(item.text)
                .font(.lfCallout.weight(.medium))
                .minimumScaleFactor(0.6)
                .lineLimit(3)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
                .padding(6)
                .frame(width: width, height: width)
                .background(CardColors(items).fill(of: item), in: Circle())
                .overlay(Circle().strokeBorder(!isStill && selected == item.id ? Theme.ink : Color.clear, lineWidth: 2))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(!isStill)
        .accessibilityHint(isStill ? "" : "Gives it more room")
        .offset(x: CGFloat(bubble.x - 0.5) * side, y: CGFloat(bubble.y - 0.5) * side)
    }

    private func resize(_ item: PageItem, _ factor: Double) {
        items = Board.resize(item.id, by: factor, wanted: showsWanted, in: items)
    }
}

// MARK: - Shrinking

/// One idea in smaller and smaller versions, with a slider to settle on one.
struct ShrinkingBoard: View {
    @Binding var items: [PageItem]
    let isStill: Bool

    /// The settled version, or the newest while there isn't one.
    private var shown: Int { items.firstIndex(where: \.isPlaced) ?? max(0, items.count - 1) }

    var body: some View {
        VStack(spacing: 14) {
            GeometryReader { proxy in
                ZStack {
                    if items.isEmpty {
                        Text("Begin with the idea as big as it is.").font(.lfCallout).foregroundStyle(.secondary)
                    } else {
                        box(proxy.size)
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            .aspectRatio(1.5, contentMode: .fit)
            .frame(maxWidth: isStill ? 380 : .infinity)
            .modifier(SoftFill())
            .animation(.easeInOut(duration: 0.3), value: shown)
            if items.count > 1 && !isStill {
                Slider(value: position, in: 0...Double(items.count - 1), step: 1) {
                    Text("Size of the idea")
                } minimumValueLabel: {
                    Text("Bigger").font(.lfCaption)
                } maximumValueLabel: {
                    Text("Smaller").font(.lfCaption)
                }
                .labelsHidden()
                .tint(Theme.teal)
                .accessibilityValue(items[shown].text)
            }
            if isStill {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(items) { item in
                        Text(item.text).font(item.isPlaced ? .lfBodyMedium : .lfBody).foregroundStyle(item.isPlaced ? Theme.ink : Theme.ink.opacity(0.6))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func box(_ size: CGSize) -> some View {
        let steps = Double(max(1, items.count - 1))
        let scale = CGFloat(0.92 - 0.44 * Double(shown) / steps)
        return Text(items[shown].text)
            .font(.lfTitle3)
            .minimumScaleFactor(0.6)
            .multilineTextAlignment(.center)
            .foregroundStyle(.white)
            .padding(12)
            .frame(width: size.width * scale, height: size.height * scale)
            .background(Theme.teal, in: RoundedRectangle(cornerRadius: 18))
    }

    private var position: Binding<Double> {
        Binding { Double(shown) } set: { new in
            let place = Int(new.rounded())
            for index in items.indices { items[index].isPlaced = index == place }
        }
    }
}

// MARK: - Versus

/// Two cards at a time. The one kept meets the next, and the rest wait.
struct VersusBoard: View {
    @Binding var items: [PageItem]
    let isStill: Bool

    private var left: [PageItem] { items.filter(\.pile.isEmpty) }
    private var waiting: [PageItem] { items.filter { !$0.pile.isEmpty } }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if isStill || left.count < 2 {
                ForEach(left) { big($0) }
            } else {
                HStack(spacing: 12) {
                    ForEach(left.prefix(2)) { item in
                        Button { withAnimation(.easeInOut(duration: 0.3)) { keep(item) } } label: { big(item) }
                            .buttonStyle(.plain)
                            .accessibilityHint("Keeps this one")
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                if left.count > 2 {
                    Text("Still to come: " + left.dropFirst(2).map(\.text).joined(separator: ", "))
                        .font(.lfCaption)
                        .foregroundStyle(.secondary)
                }
            }
            if !waiting.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Waiting").eyebrow()
                    WrapLayout(spacing: 8) {
                        ForEach(waiting) { item in
                            Button { withAnimation(.easeInOut(duration: 0.3)) { bringBack(item) } } label: { CardFace(text: item.text, look: .setDown) }
                                .buttonStyle(.plain)
                                .disabled(isStill)
                                .accessibilityHint(isStill ? "" : "Holds it up again")
                        }
                    }
                }
            }
        }
    }

    private func big(_ item: PageItem) -> some View {
        Text(item.text)
            .font(.lfTitle3)
            .multilineTextAlignment(.center)
            .foregroundStyle(.white)
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: isStill ? 80 : 150, maxHeight: .infinity)
            .background(CardColors(items).fill(of: item), in: RoundedRectangle(cornerRadius: 18))
            .contentShape(RoundedRectangle(cornerRadius: 18))
    }

    private func keep(_ kept: PageItem) {
        for item in left.prefix(2) where item.id != kept.id {
            if let index = items.firstIndex(where: { $0.id == item.id }) { items[index].pile = "Waiting" }
        }
    }

    private func bringBack(_ item: PageItem) {
        if let index = items.firstIndex(where: { $0.id == item.id }) { items[index].pile = "" }
    }
}

// MARK: - Painting

/// A few hours of a day or two, painted with cards.
struct PaintingBoard: View {
    let columns: [String]
    let rows: [String]
    @Binding var items: [PageItem]
    @Binding var selected: String?
    @Binding var isHolding: Bool
    let isStill: Bool

    /// Whether this drag paints or clears, set by the first hour it touches.
    @State private var isClearing: Bool?
    @GestureState private var isDragging = false

    private static let rowHeight: CGFloat = 46
    private static let gap: CGFloat = 6
    private var colors: CardColors { CardColors(items, colorsAll: true) }

    /// The card in hand: the tapped one, or the newest.
    private var brush: PageItem? { items.first { $0.id == selected } ?? items.last }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !items.isEmpty && !isStill {
                WrapLayout(spacing: 8) {
                    ForEach(items) { swatch($0) }
                }
            }
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .trailing, spacing: Self.gap) {
                    Text(" ").font(.lfBodyMedium)
                    ForEach(rows, id: \.self) { row in
                        Text(row).font(.lfCaption).foregroundStyle(.secondary).frame(height: Self.rowHeight)
                    }
                }
                .fixedSize()
                .accessibilityHidden(true)
                VStack(spacing: Self.gap) {
                    HStack(spacing: Self.gap) {
                        ForEach(columns, id: \.self) { Text($0).font(.lfBodyMedium).frame(maxWidth: .infinity) }
                    }
                    grid
                }
            }
        }
    }

    private func swatch(_ item: PageItem) -> some View {
        let isOn = brush?.id == item.id
        return Button { selected = selected == item.id ? nil : item.id } label: {
            Text(item.text)
                .font(.lfCallout.weight(.medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(color(of: item), in: Capsule())
                .padding(3)
                .overlay(Capsule().strokeBorder(isOn ? Theme.ink : Color.clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var grid: some View {
        let height = CGFloat(rows.count) * (Self.rowHeight + Self.gap) - Self.gap
        return GeometryReader { proxy in
            VStack(spacing: Self.gap) {
                ForEach(rows.indices, id: \.self) { row in
                    HStack(spacing: Self.gap) {
                        ForEach(columns.indices, id: \.self) { column in
                            hour(row * columns.count + column, "\(columns[column]), \(rows[row])")
                        }
                    }
                }
            }
            .contentShape(Rectangle())
            .highPriorityGesture(drag(across: proxy.size))
            .onChange(of: isDragging) {
                isHolding = isDragging
                if !isDragging { isClearing = nil }
            }
        }
        .frame(height: height)
        .allowsHitTesting(!isStill)
    }

    private func hour(_ cell: Int, _ name: String) -> some View {
        let owner = items.first { Board.cells(of: $0).contains(cell) }
        return Button { paint(cell, clearing: owner != nil && owner?.id == brush?.id) } label: {
            Text(owner?.text ?? " ")
                .font(.lfCaption.weight(.medium))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: Self.rowHeight, maxHeight: Self.rowHeight)
                .background(owner.map { color(of: $0) } ?? Theme.ink.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
                .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityValue(owner?.text ?? "Open")
    }

    private func drag(across size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .updating($isDragging) { _, dragging, _ in dragging = true }
            .onChanged { value in
                guard let cell = cell(at: value.location, in: size) else { return }
                let owner = items.first { Board.cells(of: $0).contains(cell) }
                let clearing = isClearing ?? (owner != nil && owner?.id == brush?.id)
                isClearing = clearing
                if clearing ? owner != nil : owner?.id != brush?.id { paint(cell, clearing: clearing) }
            }
    }

    private func cell(at point: CGPoint, in size: CGSize) -> Int? {
        guard size.width > 0, point.x >= 0, point.x < size.width, point.y >= 0, point.y < size.height else { return nil }
        let column = min(columns.count - 1, Int(point.x / size.width * CGFloat(columns.count)))
        let row = min(rows.count - 1, Int(point.y / size.height * CGFloat(rows.count)))
        return row * columns.count + column
    }

    private func paint(_ cell: Int, clearing: Bool) {
        guard let brush else { return }
        items = Board.paint(cell, with: clearing ? nil : brush.id, in: items)
    }

    private func color(of item: PageItem) -> Color {
        colors.fill(of: item)
    }
}
