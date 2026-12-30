import Observation
import SwiftUI

/// One line for each part of a life, in the person's own words.
@Observable
final class LifeLines {
    static let shared = LifeLines()

    private static let key = "lifeLines"

    private var lines: [String: String]

    private init() {
        lines = UserDefaults.standard.dictionary(forKey: Self.key) as? [String: String] ?? [:]
    }

    func line(for area: String) -> String { lines[area] ?? "" }

    func set(_ line: String, for area: String) {
        guard line != self.line(for: area) else { return }
        lines[area] = line.trimmed.isEmpty ? nil : line
        UserDefaults.standard.set(lines, forKey: Self.key)
    }
}

/// The whole life on one page. A part with no line yet stays open.
struct LifeView: View {
    static let title = "My designed life"
    static let summary = "A line for each part of your life, in your own words."

    @State private var areas = AreaStore.shared
    @State private var opened: ActivityStart?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(Self.title).font(.lfDisplay)
                    Text(Self.summary).font(.lfCallout).foregroundStyle(.secondary)
                }
                VStack(spacing: 0) {
                    ForEach(areas.all, id: \.self) { area in
                        Rectangle().fill(Theme.line).frame(height: 1)
                        LifeRow(area: area) { opened = ActivityStart(activity: $0) }
                    }
                }
            }
            .column()
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(Paper())
        .navigationTitle(Self.title)
        .sheet(item: $opened) { ActivityView(start: $0) }
    }
}

/// One part of a life: its line, to write or change right here, and an
/// activity that can help find it.
struct LifeRow: View {
    let area: String
    let open: (Activity) -> Void

    private var activity: Activity? { Activity.offered.first { $0.area == area } }

    @State private var lines = LifeLines.shared

    var body: some View {
        #if os(macOS)
        HStack(alignment: .firstTextBaseline, spacing: 18) {
            name.frame(width: 116, alignment: .leading)
            field
            button
        }
        .padding(.vertical, 20)
        #else
        VStack(alignment: .leading, spacing: 12) {
            name
            field
            button
        }
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        #endif
    }

    private var name: some View {
        HStack(spacing: 10) {
            Circle().fill(Theme.area(area).label).frame(width: 11, height: 11).accessibilityHidden(true)
            Text(area).font(.lfBodyMedium)
        }
    }

    private var field: some View {
        let words = lines.line(for: area)
        return TextField(area, text: Binding { words } set: { lines.set($0, for: area) }, prompt: Text("Open for now"), axis: .vertical)
            .textFieldStyle(.plain)
            .labelsHidden()
            .font(.lfTitle3)
            .lineLimit(1...4)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var button: some View {
        if let activity {
            Button(activity.title) { open(activity) }
                .buttonStyle(OutlineButtonStyle(isSmall: true))
                .fixedSize()
        }
    }
}
