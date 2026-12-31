import Observation
import SwiftData
import SwiftUI

/// One line for each part of a life, in the person's own words.
@Observable
final class LifeLines {
    static var shared: LifeLines { Keeping.pick(own) { LifeLines(in: Keeping.defaults) } }
    private static let own = LifeLines(in: .standard)

    private static let key = "lifeLines"

    private var lines: [String: String]

    private let defaults: UserDefaults

    private init(in defaults: UserDefaults) {
        self.defaults = defaults
        lines = defaults.dictionary(forKey: Self.key) as? [String: String] ?? [:]
    }

    func line(for area: String) -> String { lines[area] ?? "" }

    func set(_ line: String, for area: String) {
        guard line != self.line(for: area) else { return }
        lines[area] = line.trimmed.isEmpty ? nil : line
        defaults.set(lines, forKey: Self.key)
    }
}

/// Where My designed life can lead: an area's page, then something on it.
enum LifeStop: Hashable {
    case area(String)
    case log(LogItem)
    case page(WorkbookPage)
    /// By its key, since joint pages have a store of their own.
    case joint(String)
}

struct LifeStopView: View {
    let stop: LifeStop

    var body: some View {
        switch stop {
        case .area(let area): AreaView(area: area).id(area)
        case .log(let item): LogItemView(item: item)
        case .page(let page): WorkbookPageView(page: page)
        case .joint(let key): JointPageView(pageKey: key)
        }
    }
}

/// My designed life and the pages in it. On the Mac each area is a row of the
/// sidebar. On iPhone the areas open from the list.
struct LifeSection: View {
    @Bindable private var state = AppState.shared

    var body: some View {
        NavigationStack(path: $state.lifePath) {
            root.navigationDestination(for: LifeStop.self) { LifeStopView(stop: $0) }
        }
    }

    @ViewBuilder
    private var root: some View {
        #if os(macOS)
        if let area = state.lifeArea {
            AreaView(area: area).id(area)
        } else {
            LifeView()
        }
        #else
        LifeView()
        #endif
    }
}

/// The whole life on one page. A part with no line yet stays open.
struct LifeView: View {
    static let title = "My designed life"
    static let summary = "A line for each part of your life, in your own words."

    @State private var areas = AreaStore.shared
    @State private var places = LifePlaces.shared
    @Query(sort: \Note.createdAt, order: .reverse) private var notes: [Note]
    @State private var adding = false
    @State private var newName = ""
    @State private var designing = false

    /// Pages no area shows, so none can go missing.
    private var unplaced: [Note] {
        notes.filter { note in (note.isUnderway || note.isResting) && !note.areas.contains(where: areas.all.contains) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(Self.title).font(.lfDisplay)
                    Text(Self.summary).font(.lfCallout).foregroundStyle(.secondary)
                }
                VStack(spacing: 14) {
                    LifeWheel().frame(maxWidth: 420)
                    Text(areas.all.contains { places.closeness(of: $0) != nil }
                         ? "The fuller a petal, the closer you feel to the life you want there."
                         : "Open a petal to set how close it feels to the life you want.")
                        .font(.lfCallout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                VStack(spacing: 0) {
                    ForEach(areas.all, id: \.self) { area in
                        Rectangle().fill(Theme.line).frame(height: 1)
                        Button { AppState.shared.openLife(area) } label: { LifeRow(area: area) }
                            .buttonStyle(.plain)
                    }
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
                if !unplaced.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Under way, without an area").eyebrow()
                        ForEach(unplaced) { note in
                            NavigationLink(value: LifeStop.log(.note(note))) { ThoughtRow(note: note) }
                                .buttonStyle(.plain)
                        }
                    }
                }
                if Together.shared.isAvailable { together }
                Button("Add an area") {
                    newName = ""
                    adding = true
                }
                .buttonStyle(.outline)
            }
            .column()
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(Paper())
        #if os(macOS)
        .navigationTitle(Self.title)
        #else
        // The title is already at the top of the page.
        .navigationTitle("Life")
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .modifier(DesignTogether(isPresented: $designing, areas: []))
        .alert("Add an area", isPresented: $adding) {
            TextField("Name", text: $newName)
            Button("Cancel", role: .cancel) {}
            Button("Add") { _ = areas.add(newName) }
        } message: {
            Text("A part of your life, such as Home or Learning.")
        }
    }

    /// Joint pages have a short list of their own. The petals don't change,
    /// because how close each part feels is only the person's to say.
    private var together: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Together").eyebrow()
            ForEach(Together.shared.pages) { page in
                NavigationLink(value: LifeStop.joint(page.key)) { JointRow(page: page) }
                    .buttonStyle(.plain)
            }
            Button("Design something together") { designing = true }.buttonStyle(.outline)
        }
    }
}

/// One part of a life and its line. It opens the area's page.
struct LifeRow: View {
    let area: String

    private var name: some View {
        HStack(spacing: 10) {
            Image(systemName: AreaStore.shared.symbols[area] ?? SymbolMatcher.fallback)
                .symbolVariant(.fill)
                .foregroundStyle(Theme.area(area).label)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(AreaStore.shared.name(of: area)).font(.lfBodyMedium)
        }
    }

    private var line: String { LifeLines.shared.line(for: area).trimmed }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            #if os(macOS)
            name.frame(width: 150, alignment: .leading)
            words
            #else
            VStack(alignment: .leading, spacing: 8) {
                name
                words
            }
            #endif
            Image(systemName: "chevron.right")
                .font(.lfCaption)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
        .foregroundStyle(Theme.ink)
        .padding(.vertical, 18)
        .contentShape(Rectangle())
    }

    private var words: some View {
        Text(line.isEmpty ? "Open for now" : line)
            .font(line.isEmpty ? .lfTitle3.weight(.regular) : .lfTitle3)
            .foregroundStyle(line.isEmpty ? .secondary : .primary)
            .lineSpacing(3)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
