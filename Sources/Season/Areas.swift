import Foundation
import Observation
import SwiftUI

/// The areas of someone's life. They begin with five, and people add their own.
@Observable
final class AreaStore {
    static let shared = AreaStore()

    private static let key = "lifeAreas"

    private(set) var all: [String]

    private init() {
        let saved = UserDefaults.standard.stringArray(forKey: Self.key) ?? []
        all = saved.isEmpty ? ["Work", "Personal", "Social", "Impact", "Recreation"] : saved
    }

    /// Returns the area's name as it's kept, or nil when there's nothing to add.
    func add(_ name: String) -> String? {
        let name = name.trimmed
        guard !name.isEmpty else { return nil }
        if let existing = all.first(where: { $0.localizedCaseInsensitiveCompare(name) == .orderedSame }) {
            return existing
        }
        all.append(name)
        UserDefaults.standard.set(all, forKey: Self.key)
        return name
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

/// Tap the areas a day, week or month touched.
struct AreaPicker: View {
    @Binding var selection: [String]

    @State private var store = AreaStore.shared
    @State private var adding = false
    @State private var newName = ""

    /// Everything on offer, plus any older name this entry already holds.
    private var names: [String] { store.all + selection.filter { !store.all.contains($0) } }

    var body: some View {
        WrapLayout(spacing: 8) {
            ForEach(names, id: \.self) { name in
                let isOn = selection.contains(name)
                Button(name) {
                    if isOn { selection.removeAll { $0 == name } } else { selection.append(name) }
                }
                .buttonStyle(ChipStyle(isOn: isOn))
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
                if let name = store.add(newName), !selection.contains(name) { selection.append(name) }
            }
        }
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
