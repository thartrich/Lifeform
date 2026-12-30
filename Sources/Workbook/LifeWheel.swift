import SwiftUI

/// A petal for each part of a life, around an open middle. How far a petal is
/// filled is how close the person says it is to the life they want. One they
/// haven't placed is an outline.
struct LifeWheel: View {
    /// The one that keeps its color while the rest go quiet. nil lights all.
    var lit: String?

    @State private var store = AreaStore.shared
    @State private var places = LifePlaces.shared
    @State private var bloom: Bloom
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The circles, then the wheel, then what each petal holds.
    enum Bloom: Int { case seed, circles, open, settled }
    /// Once each time the app opens.
    @MainActor private static var hasBloomed = false

    init(lit: String? = nil) {
        self.lit = lit
        _bloom = State(initialValue: lit == nil && !Self.hasBloomed ? .seed : .settled)
    }

    var body: some View {
        let symbols = store.symbols
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            ZStack {
                ForEach(Array(store.all.enumerated()), id: \.element) { index, area in
                    let outline = PetalOutline(index: index, count: store.all.count)
                    Button { if area != lit { AppState.shared.openLife(area) } } label: {
                        Petal(outline: outline, name: store.name(of: area), symbol: symbols[area] ?? SymbolMatcher.fallback,
                              color: Theme.area(area), closeness: places.closeness(of: area),
                              showsName: lit == nil, isQuiet: lit != nil && lit != area, bloom: reduceMotion ? .settled : bloom, size: size)
                            // Every petal fills the same square, so only its own shape takes a tap.
                            .contentShape(PetalShape(outline: outline, level: 1))
                    }
                    .buttonStyle(.plain)
                    .contentShape(.accessibility, PetalShape(outline: outline, level: 1))
                    .accessibilityLabel(store.name(of: area))
                    .accessibilityValue(places.words(for: area))
                    .accessibilityAddTraits(lit == area ? .isSelected : [])
                    .animation(.spring(duration: 0.55, bounce: 0.25).delay(bloom == .circles ? Double(index) * 0.07 : 0), value: bloom)
                }
            }
            .frame(width: size, height: size)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .task { await open() }
    }

    private func open() async {
        guard bloom != .settled else { return }
        guard !Self.hasBloomed, !reduceMotion else {
            bloom = .settled
            return
        }
        Self.hasBloomed = true
        for (next, wait) in [(Bloom.circles, 150), (.open, 850), (.settled, 750)] {
            try? await Task.sleep(for: .milliseconds(wait))
            bloom = next
        }
    }
}

/// One petal. Its symbol and name are drawn twice, in color on the pale petal
/// and in white on the filled part, so they stay readable wherever it stops.
private struct Petal: View {
    let outline: PetalOutline
    let name: String
    let symbol: String
    let color: AreaColor
    let closeness: Double?
    /// The page of one area already has its name at the top.
    let showsName: Bool
    let isQuiet: Bool
    let bloom: LifeWheel.Bloom
    let size: CGFloat

    /// The whole petal, which grows out of the first circle.
    private var whole: Double { bloom.rawValue < LifeWheel.Bloom.open.rawValue ? 0 : 1 }
    private var filled: Double { bloom == .settled ? closeness ?? 1 : whole }
    private var isOpen: Bool { bloom == .settled && closeness == nil }

    var body: some View {
        let edge = PetalShape(outline: outline, level: whole)
        ZStack {
            edge.fill(quiet(color.label.opacity(isOpen ? 0.07 : 0.18), 0.05))
            edge.stroke(quiet(color.label.opacity(isOpen ? 0.5 : 0), 0), lineWidth: 1.5)
            marks(quiet(color.label, 0.35), quiet(color.label, 0.35))
            ZStack {
                Rectangle().fill(quiet(color.fill, 0.14))
                ForEach([0.0, 1.0 / 3, 2.0 / 3], id: \.self) { ring in
                    PetalShape(outline: outline, level: ring).stroke(Color.white.opacity(isQuiet ? 0 : 0.3), lineWidth: 1)
                }
                marks(quiet(.white, 0.4), quiet(.white, 0.4))
            }
            .clipShape(PetalShape(outline: outline, level: filled))
            .opacity(isOpen ? 0 : 1)
        }
        .frame(width: size, height: size)
        .scaleEffect(bloom == .seed ? 0.01 : 1)
        .opacity(bloom == .seed ? 0 : 1)
    }

    private func quiet(_ color: Color, _ strength: Double) -> Color {
        isQuiet ? Theme.ink.opacity(strength) : color
    }

    @ViewBuilder
    private func marks(_ symbolColor: Color, _ nameColor: Color) -> some View {
        let half = size / 2
        Image(systemName: symbol)
            .symbolVariant(.fill)
            .font(.system(size: half * min(0.15, outline.heartRadius)))
            .foregroundStyle(symbolColor)
            .position(point(outline.heart))
        // Whole or not at all. The list under the wheel has every name.
        ViewThatFits(in: .horizontal) {
            Text(name).font(.system(size: max(11, half * 0.075), weight: .semibold)).lineLimit(1).fixedSize()
            Color.clear.frame(width: 1, height: 1)
        }
        .foregroundStyle(nameColor)
        .frame(width: half * outline.nameWidth)
        .position(point(outline.nameDistance))
        .opacity(showsName ? whole : 0)
    }

    private func point(_ distance: Double) -> CGPoint {
        CGPoint(x: size / 2 * (1 + distance * cos(outline.angle)), y: size / 2 * (1 + distance * sin(outline.angle)))
    }
}

private struct PetalShape: Shape {
    let outline: PetalOutline
    var level: Double

    nonisolated var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    nonisolated func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / 2
        var path = Path()
        for arc in outline.arcs(level) where arc.sweep > 0.0001 {
            path.addRelativeArc(center: CGPoint(x: rect.midX + arc.x * scale, y: rect.midY + arc.y * scale),
                                radius: arc.radius * scale, startAngle: .radians(arc.start), delta: .radians(arc.sweep))
        }
        path.closeSubpath()
        return path
    }
}

/// Where a part of life sits, set by hand. Nothing is set until they slide it.
struct ClosenessSlider: View {
    let area: String

    @State private var places = LifePlaces.shared

    var body: some View {
        let isPlaced = places.closeness(of: area) != nil
        VStack(alignment: .leading, spacing: 10) {
            Text("How close does this feel to the life you want?").font(.lfBodyMedium)
            Slider(value: Binding { places.closeness(of: area) ?? 0.5 } set: { places.set($0, for: area) }, in: 0...1) {
                Text("How close it feels")
            } minimumValueLabel: {
                Text("Further").font(.lfCaption).foregroundStyle(.secondary)
            } maximumValueLabel: {
                Text("Closer").font(.lfCaption).foregroundStyle(.secondary)
            }
            .labelsHidden()
            .tint(isPlaced ? Theme.area(area).label : Color.gray.opacity(0.4))
            .accessibilityValue(places.words(for: area))
            HStack {
                Text(isPlaced ? "Where I stand shows it here too." : "Not placed yet. Slide it when you know.")
                    .font(.lfCaption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 12)
                if isPlaced {
                    Button("Leave it open") { withAnimation { places.set(nil, for: area) } }
                        .font(.lfCaption)
                        .buttonStyle(.borderless)
                        .foregroundStyle(Theme.tealLabel)
                }
            }
        }
    }
}

extension AreaStore {
    /// A symbol for each area, no two alike while there are enough. An added
    /// or renamed one takes the closest to its name.
    var symbols: [String: String] {
        let first = ["Work": "briefcase", "Personal": "person", "Social": "person.2", "Impact": "globe", "Recreation": "figure.hiking"]
        var found: [String: String] = [:]
        for area in all where name(of: area) == area { found[area] = first[area] }
        for area in all where found[area] == nil {
            let close = SymbolMatcher.ranked(title: name(of: area), line: "")
            let used = Set(found.values)
            found[area] = close.first { !used.contains($0) } ?? first[area] ?? SymbolMatcher.symbols.first { !used.contains($0) }
        }
        return found
    }
}
