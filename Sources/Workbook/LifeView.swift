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
    /// Every activity, with the pages made in them.
    case activities
    /// The season they're in, or one that's closed.
    case season(Season?)
    case principles, addPrinciples, editPrinciples
}

struct LifeStopView: View {
    let stop: LifeStop

    var body: some View {
        switch stop {
        case .area(let area): AreaView(area: area).id(area)
        case .log(let item): LogItemView(item: item)
        case .page(let page): WorkbookPageView(page: page)
        case .joint(let key): JointPageView(pageKey: key)
        case .activities: WorkbookView()
        case .season(let past): if let past { PastSeasonView(season: past) } else { SeasonView() }
        case .principles: LiveByView()
        case .addPrinciples: PrincipleAddView()
        case .editPrinciples: PrincipleListView()
        }
    }
}

/// The whole life, or one part of it. The parts are in a row at the top,
/// unless a sidebar already lists them or there's only one.
struct LifeSection: View {
    /// The part whose row in an iPad's sidebar this is. nil for Life itself.
    var row: String?

    private let state = AppState.shared
    private let areas = AreaStore.shared

    /// Only the row that's showing holds what's open, so two never do at once.
    private var isShowing: Bool { row == (state.hasSidebar && areas.all.count > 1 ? state.shownPart : nil) }

    private var showsParts: Bool {
        #if os(macOS)
        false
        #else
        areas.all.count > 1 && !state.hasSidebar
        #endif
    }

    var body: some View {
        NavigationStack(path: Binding { isShowing ? state.lifePath : [] } set: { if isShowing { state.lifePath = $0 } }) {
            root.navigationDestination(for: LifeStop.self) { LifeStopView(stop: $0) }
        }
    }

    @ViewBuilder
    private var root: some View {
        if showsParts {
            page.safeAreaBar(edge: .top) {
                AreaTabs(selection: Binding { state.shownPart } set: { state.openLife($0) })
                    .padding(.horizontal, 24)
                    .padding(.vertical, 8)
            }
        } else {
            page
        }
    }

    @ViewBuilder
    private var page: some View {
        if let area = row ?? state.shownPart {
            AreaView(area: area, isFront: true).id(area)
        } else {
            LifeView()
        }
    }
}

/// The whole life on one page. A part with no line yet stays open.
struct LifeView: View {
    static let title = "My designed life"
    static let summary = "What you're focusing on now, and a line for each part of your life."

    @State private var areas = AreaStore.shared
    @State private var places = LifePlaces.shared
    @Query(sort: \Note.createdAt, order: .reverse) private var notes: [Note]
    @Query(sort: \WorkbookPage.updatedAt, order: .reverse) private var pages: [WorkbookPage]
    @State private var arranging = false
    @State private var designing = false
    @State private var opened: ActivityStart?

    /// Pages no area shows, so none can go missing.
    private var unplaced: [Note] { notes.filter { ($0.isUnderway || $0.isResting) && $0.hasNoPart } }
    private var begun: [WorkbookPage] { pages.filter { $0.keptAt == nil && $0.hasNoPart } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(Self.title).font(.lfDisplay)
                    Text(Self.summary).font(.lfCallout).foregroundStyle(.secondary)
                }
                SeasonHome()
                // One or two petals say nothing.
                if areas.all.count > 2 {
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
                }
                VStack(spacing: 0) {
                    ForEach(areas.all, id: \.self) { area in
                        Rectangle().fill(Theme.line).frame(height: 1)
                        Button { AppState.shared.openLife(area) } label: { LifeRow(area: area) }
                            .buttonStyle(.plain)
                    }
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
                if !unplaced.isEmpty || !begun.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Under way, for no one part").eyebrow()
                        ForEach(unplaced) { note in
                            NavigationLink(value: LifeStop.log(.note(note))) { ThoughtRow(note: note) }
                                .buttonStyle(.plain)
                        }
                        ForEach(begun) { page in
                            Button { opened = ActivityStart(activity: page.activity, page: page) } label: { PageCard(page: page) }
                                .buttonStyle(.plain)
                        }
                    }
                }
                if Together.shared.isAvailable { together }
                whole
                VStack(alignment: .leading, spacing: 14) {
                    if !areas.aside.isEmpty { AsideParts() }
                    Button("Add, reorder or set aside a part") { arranging = true }.buttonStyle(.outline)
                }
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
        .sheet(item: $opened) { ActivityView(start: $0) }
        .sheet(isPresented: $arranging) { PartsView() }
    }

    /// Activities that look at everything at once.
    private var whole: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("For your whole life").eyebrow()
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12, alignment: .top)], alignment: .leading, spacing: 12) {
                ForEach(Activity.offered.filter { $0.home == .wholeLife }) { activity in
                    Button { opened = ActivityStart(activity: activity) } label: { ActivityCard(activity: activity) }
                        .buttonStyle(.plain)
                }
            }
            NavigationLink("All activities", value: LifeStop.activities).buttonStyle(.outline).padding(.top, 4)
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
