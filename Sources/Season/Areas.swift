import Foundation
import Observation
import SwiftUI

/// The areas of someone's life. They begin with five, and people add their own.
///
/// Everything saved remembers an area by the name it first had. Renaming one
/// changes only what's shown, so its days, pages and line all stay with it.
@Observable
final class AreaStore {
    static var shared: AreaStore { Keeping.pick(own) { AreaStore(in: Keeping.defaults) } }
    private static let own = AreaStore(in: .standard)

    private static let key = "lifeAreas"
    private static let namesKey = "lifeAreaNames"

    private(set) var all: [String]
    /// Only the areas that have been renamed.
    private var names: [String: String]

    private let defaults: UserDefaults

    private init(in defaults: UserDefaults) {
        self.defaults = defaults
        let saved = defaults.stringArray(forKey: Self.key) ?? []
        all = saved.isEmpty ? ["Work", "Personal", "Social", "Impact", "Recreation"] : saved
        names = defaults.dictionary(forKey: Self.namesKey) as? [String: String] ?? [:]
    }

    /// What the person calls it now.
    func name(of area: String) -> String { names[area] ?? area }

    /// "Work, Impact" for a list of areas.
    func names(of areas: [String]) -> String { areas.map { name(of: $0) }.joined(separator: ", ") }

    /// Leaves it as it was when the name is empty or another area has it.
    func rename(_ area: String, to name: String) {
        let name = name.trimmed
        guard !name.isEmpty, !all.contains(where: { $0 != area && isSame(self.name(of: $0), name) }) else { return }
        names[area] = name == area ? nil : name
        defaults.set(names, forKey: Self.namesKey)
    }

    private func isSame(_ one: String, _ other: String) -> Bool {
        one.localizedCaseInsensitiveCompare(other) == .orderedSame
    }

    /// Returns the area as it's kept, or nil when there's nothing to add.
    func add(_ name: String) -> String? {
        let name = name.trimmed
        guard !name.isEmpty else { return nil }
        if let existing = all.first(where: { isSame(self.name(of: $0), name) }) { return existing }
        // A renamed area still holds its first name, so this one needs another.
        var area = name
        while all.contains(where: { isSame($0, area) }) { area += " 2" }
        if area != name {
            names[area] = name
            defaults.set(names, forKey: Self.namesKey)
        }
        all.append(area)
        defaults.set(all, forKey: Self.key)
        return area
    }
}

/// The color of a life area.
struct AreaColor {
    /// Behind white words. The same in light and dark.
    let fill: Color
    /// Words, outlines and dots, lighter in dark mode so they stay readable.
    let label: Color

    static let teal = AreaColor(fill: Theme.teal, label: Theme.tealLabel)
}

/// An area's color, always beside its name. White on a selected sidebar row.
struct AreaDot: View {
    let area: String
    var size: CGFloat = 11
    /// An outline, for an area that's resting.
    var isHollow = false

    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        let color = prominence == .increased ? Color.white : Theme.area(area).label
        ZStack {
            if isHollow { Circle().strokeBorder(color, lineWidth: 2) } else { Circle().fill(color) }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// The dots of a few areas in a row, read aloud by name.
struct AreaDots: View {
    let areas: [String]

    var body: some View {
        if !areas.isEmpty {
            HStack(spacing: 5) {
                ForEach(areas, id: \.self) { AreaDot(area: $0) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(AreaStore.shared.names(of: areas))
            .help(AreaStore.shared.names(of: areas))
        }
    }
}

struct AreaName: View {
    let area: String
    var isHollow = false

    var body: some View {
        HStack(spacing: 10) {
            AreaDot(area: area, isHollow: isHollow)
            Text(AreaStore.shared.name(of: area)).font(.lfBodyMedium)
        }
    }
}

/// All, then a tab for each area. All is teal, and each area takes its color.
struct AreaTabs: View {
    /// nil is All.
    @Binding var selection: String?
    var canAdd = false

    @State private var store = AreaStore.shared
    @State private var adding = false
    @State private var newName = ""

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                tab("All", isOn: selection == nil) { selection = nil }
                ForEach(store.all, id: \.self) { area in
                    tab(store.name(of: area), isOn: selection == area, color: Theme.area(area)) { selection = area }
                }
                if canAdd { addButton }
            }
            .padding(.vertical, 1)
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .alert("Add an area", isPresented: $adding) {
            TextField("Name", text: $newName)
            Button("Cancel", role: .cancel) {}
            Button("Add") {
                if let added = store.add(newName) { selection = added }
            }
        } message: {
            Text("A part of your life, such as Home or Learning.")
        }
    }

    private var addButton: some View {
        Button {
            newName = ""
            adding = true
        } label: {
            // The empty words keep it as tall as the others.
            ZStack {
                Text(" ")
                Image(systemName: "plus")
            }
        }
        .buttonStyle(ChipStyle(isOn: false))
        .accessibilityLabel("Add an area")
    }

    private func tab(_ name: String, isOn: Bool, color: AreaColor = .teal, action: @escaping () -> Void) -> some View {
        Button(name, action: action)
            .buttonStyle(ChipStyle(isOn: isOn, color: color))
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Tap the areas a day, week or month touched.
struct AreaPicker: View {
    @Binding var selection: [String]
    /// Shown before the rest, such as the season's own.
    var first: [String] = []
    /// Choosing one lets go of the last.
    var isSingle = false

    @State private var store = AreaStore.shared
    @State private var adding = false
    @State private var newName = ""

    /// Everything on offer, plus any older name this entry already holds.
    private var offered: [String] {
        let all = store.all + selection.filter { !store.all.contains($0) }
        return all.filter { first.contains($0) } + all.filter { !first.contains($0) }
    }

    var body: some View {
        WrapLayout(spacing: 8) {
            ForEach(offered, id: \.self) { area in
                let isOn = selection.contains(area)
                Button(store.name(of: area)) {
                    if isOn { selection.removeAll { $0 == area } } else { choose(area) }
                }
                .buttonStyle(ChipStyle(isOn: isOn, color: Theme.area(area)))
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
            Button("Add", systemImage: "plus") {
                newName = ""
                adding = true
            }
            .buttonStyle(ChipStyle(isOn: false))
        }
        .alert("Add an area", isPresented: $adding) {
            TextField("Name", text: $newName)
            Button("Cancel", role: .cancel) {}
            Button("Add") {
                if let area = store.add(newName), !selection.contains(area) { choose(area) }
            }
        }
    }

    private func choose(_ area: String) {
        if isSingle { selection = [area] } else { selection.append(area) }
    }
}

struct ChipStyle: ButtonStyle {
    let isOn: Bool
    var color: AreaColor = .teal

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.lfCallout.weight(.medium))
            .foregroundStyle(isOn ? Color.white : color.label)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(isOn ? color.fill : Color.clear, in: Capsule())
            .overlay(Capsule().strokeBorder(isOn ? color.fill : color.label, lineWidth: 1))
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Places views in a row and wraps to the next line when they run out of room.
struct WrapLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let origins = arrange(subviews, width: bounds.width).origins
        for (subview, origin) in zip(subviews, origins) {
            subview.place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y),
                          proposal: fitting(subview, width: bounds.width).proposal)
        }
    }

    /// Its natural size, or as many lines as it needs when that's too wide.
    private func fitting(_ subview: LayoutSubview, width: CGFloat) -> (size: CGSize, proposal: ProposedViewSize) {
        let natural = subview.sizeThatFits(.unspecified)
        guard natural.width > width else { return (natural, .unspecified) }
        let narrow = ProposedViewSize(width: width, height: nil)
        return (subview.sizeThatFits(narrow), narrow)
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> (size: CGSize, origins: [CGPoint]) {
        var origins: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            let size = fitting(subview, width: width).size
            if x > 0 && x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return (CGSize(width: widest, height: y + rowHeight), origins)
    }
}
