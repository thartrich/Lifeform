import SwiftData
import SwiftUI

/// One part of a life: its line and how close it feels, then this season and
/// what helps with it, what else is under way, something to try, and so far. A section appears once there's something to
/// put in it.
struct AreaView: View {
    let area: String
    /// It's what Life shows, not a page opened on top.
    let isFront: Bool

    @Query(sort: \Entry.date, order: .reverse) private var entries: [Entry]
    @Query(sort: \Note.createdAt, order: .reverse) private var notes: [Note]
    @Query(sort: \WorkbookPage.updatedAt, order: .reverse) private var pages: [WorkbookPage]

    @Query(sort: \Season.startedAt, order: .reverse) private var seasons: [Season]
    @Environment(\.modelContext) private var context

    @State private var lines = LifeLines.shared
    @State private var areas = AreaStore.shared
    /// Held from when the page opens, so nothing jumps while they type.
    @State private var beganOpen: Bool
    @State private var opened: ActivityStart?
    @State private var renaming = false
    @State private var newName = ""
    @State private var designing = false
    @State private var arranging = false

    init(area: String, isFront: Bool = false) {
        self.area = area
        self.isFront = isFront
        _beganOpen = State(initialValue: LifeLines.shared.line(for: area).trimmed.isEmpty)
    }

    private var name: String { areas.name(of: area) }
    /// With one part, this page is the whole of Life, so what belongs to no
    /// part is here too.
    private var isOnly: Bool { isFront && areas.all.count == 1 }
    private var season: Season? { seasons.first { $0.isOpen } }
    private var touched: [LogItem] { LogItem.all(entries, notes.filter { !$0.isUnderway && !$0.isResting && !$0.isMilestone }).filter { $0.areas.contains(area) } }
    /// The season, when this part is one it's for.
    private var leaning: Season? { season.flatMap { !isOnly && $0.areas.contains(area) ? $0 : nil } }
    private var helping: [Note] { leaning.map { SeasonHelp.notes(for: $0, in: notes).filter(isHere) } ?? [] }
    private var helpingPages: [WorkbookPage] {
        leaning.map { SeasonHelp.pages(for: $0, in: pages).filter { $0.activity.area == area } } ?? []
    }
    private func isHelping(_ note: Note) -> Bool { leaning.map(note.helps) ?? false }
    private func isHelping(_ page: WorkbookPage) -> Bool { leaning.map(page.helps) ?? false }
    /// The commitment's page, which This season already shows.
    private var promise: Note? {
        guard let season, season.areas.contains(area) else { return nil }
        return SeasonPage.page(of: season, in: notes)
    }
    private func isHere(_ note: Note) -> Bool { note.areas.contains(area) || (isOnly && note.hasNoPart) }
    private var underway: [Note] { notes.filter { $0.isUnderway && isHere($0) && $0.key != promise?.key && !isHelping($0) } }
    private var begun: [WorkbookPage] { pages.filter { $0.keptAt == nil && ($0.activity.area == area || (isOnly && $0.hasNoPart)) && !isHelping($0) } }
    private var shared: [JointPage] {
        guard Together.shared.isAvailable else { return [] }
        return isOnly ? Together.shared.pages : Together.shared.pages(in: area)
    }
    private var milestones: [Note] { notes.filter { $0.isMilestone && $0.areas.contains(area) }.sorted { $0.day > $1.day } }
    private var yours: [Note] { notes.filter { !$0.yours.isEmpty && $0.areas.contains(area) } }
    private var resting: [Note] { notes.filter { $0.isResting && isHere($0) } }
    private var kept: [WorkbookPage] { pages.filter { $0.keptAt != nil && $0.activity.area == area } }
    /// What helps with the season is shown there.
    private var keptHere: [WorkbookPage] { kept.filter { !isHelping($0) } }
    private var hasPast: Bool { !milestones.isEmpty || !yours.isEmpty || !keptHere.isEmpty || !touched.isEmpty || !resting.isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 44) {
                VStack(alignment: .leading, spacing: 24) {
                    Text(name).font(.lfDisplay).foregroundStyle(Theme.area(area).label)
                    if areas.aside.contains(area) { setAside }
                    if let leaning, leaning.home == area { thisSeason(leaning) }
                    VStack(alignment: .leading, spacing: 14) {
                        if beganOpen {
                            Text("What do you want this part of your life to be?")
                                .font(.lfTitle3)
                                .lineSpacing(3)
                        }
                        line
                    }
                    ClosenessSlider(area: area)
                }
                // The whole of Life is here, so the season is too.
                if isOnly { SeasonHome() }
                if let leaning, leaning.home != area { thisSeason(leaning) }
                current
                if !ideas.isEmpty { activities }
                if hasPast { soFar }
                if isOnly, !areas.aside.isEmpty { AsideParts() }
            }
            .column()
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(Paper())
        #if os(macOS)
        .navigationTitle(name)
        #else
        // The parts are in a row above it there, or its name is on the page.
        .navigationTitle(isFront ? "Life" : name)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("Rename…", systemImage: "pencil") {
                        newName = name
                        renaming = true
                    }
                    if areas.aside.contains(area) {
                        Button("Bring back", systemImage: "arrow.uturn.backward") { areas.bringBack(area) }
                    } else if areas.all.count > 1 {
                        Button("Set aside", systemImage: "tray.and.arrow.down") {
                            AppState.shared.openLife(nil)
                            areas.setAside(area)
                        }
                    }
                    Button("Add or reorder parts…", systemImage: "arrow.up.arrow.down") { arranging = true }
                } label: {
                    Label("More", systemImage: "ellipsis")
                }
                .menuIndicator(.hidden)
                .help("Rename, set aside or reorder")
            }
        }
        .alert("Rename \(name)", isPresented: $renaming) {
            TextField("Name", text: $newName)
            Button("Cancel", role: .cancel) {}
            Button("Rename") { areas.rename(area, to: newName) }
        } message: {
            Text("Everything you've kept for it stays with it.")
        }
        .sheet(item: $opened) { ActivityView(start: $0) }
        .sheet(isPresented: $arranging) { PartsView() }
        .modifier(DesignTogether(isPresented: $designing, areas: [area]))
    }

    private var setAside: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Set aside. Everything in it is kept.").font(.lfBody).foregroundStyle(.secondary)
            Button("Bring it back") { areas.bringBack(area) }.buttonStyle(OutlineButtonStyle(isSmall: true))
        }
    }

    // MARK: Under way

    private var isResting: Bool { !isOnly && season?.resting.contains(area) == true }
    private var hasCurrent: Bool {
        isResting || !underway.isEmpty || !shared.isEmpty || !begun.isEmpty
    }

    /// Their pages, the ones they share and any activity
    /// they've begun, all in one place.
    @ViewBuilder
    private var current: some View {
        if hasCurrent || Together.shared.isAvailable {
            section(helping.isEmpty && helpingPages.isEmpty ? "Under way" : "Also under way") {
                if let season, isResting { resting(season) }
                ForEach(underway) { note in
                    NavigationLink(value: LifeStop.log(.note(note))) { ThoughtRow(note: note) }.buttonStyle(.plain)
                }
                ForEach(shared) { page in
                    NavigationLink(value: LifeStop.joint(page.key)) { JointRow(page: page) }.buttonStyle(.plain)
                }
                ForEach(begun) { page in
                    Button { opened = ActivityStart(activity: page.activity, page: page) } label: { PageCard(page: page) }
                        .buttonStyle(.plain)
                        .accessibilityHint("Pick it up again")
                }
                if !hasCurrent {
                    Text(leaning == nil ? "Nothing yet. Say what's on your mind on Today, or try something below." : "Nothing else yet.")
                        .font(.lfBody)
                        .foregroundStyle(.secondary)
                        .lineSpacing(3)
                }
                // Someone joins one page here, never the area itself.
                if Together.shared.isAvailable {
                    Button("Design something together") { designing = true }.buttonStyle(OutlineButtonStyle(isSmall: true)).padding(.top, 4)
                }
            }
        }
    }

    // MARK: So far

    private var soFar: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("So far").font(.lfTitle3.weight(.bold)).accessibilityAddTraits(.isHeader)
            if !milestones.isEmpty { marked }
            if !yours.isEmpty { YoursNow(notes: yours, opens: true) }
            if !keptHere.isEmpty { made }
            if !touched.isEmpty { lately }
            if !resting.isEmpty { pages("Resting", resting) }
        }
    }

    private var line: some View {
        let words = lines.line(for: area)
        return TextField("Your line for \(name)",
                         text: Binding { words } set: { lines.set($0, for: area) },
                         prompt: Text("Write a line, or leave it open for now"),
                         axis: .vertical)
            .textFieldStyle(.plain)
            .labelsHidden()
            .font(.lfTitle3)
            .lineLimit(1...6)
            .padding(16)
            .modifier(SoftFill())
    }

    // MARK: This season

    /// Where the season is heading, and what helps from this part.
    private func thisSeason(_ season: Season) -> some View {
        section("This season") {
            NavigationLink(value: LifeStop.season(nil)) { seasonCard(season, step: promise?.step ?? "") }
                .buttonStyle(.plain)
                .accessibilityHint("Opens your season")
            if !helping.isEmpty || !helpingPages.isEmpty {
                Text("What helps from here").eyebrow().padding(.top, 10)
                ForEach(helping) { note in
                    NavigationLink(value: LifeStop.log(.note(note))) { ThoughtRow(note: note) }.buttonStyle(.plain)
                }
                ForEach(helpingPages) { HelpingPage(page: $0) }
            }
        }
    }

    @ViewBuilder
    private func resting(_ season: Season) -> some View {
        Text("Resting this season, because you chose to let it.").font(.lfBody)
        Button("Stop resting it") {
            season.resting.removeAll { $0 == area }
            try? context.save()
        }
        .buttonStyle(OutlineButtonStyle(isSmall: true))
    }

    /// A short list. The petal doesn't fill by itself, because how close this
    /// part of life feels is only the person's to say.
    private var marked: some View {
        group("Moments") {
            MilestoneList(notes: Array(milestones.prefix(3)), showsArea: false)
            if milestones.count > 3 {
                Button("See all in Look back") { AppState.shared.openLog(area, milestones: true) }
                    .buttonStyle(.outline)
                    .padding(.top, 4)
            }
        }
    }

    private func seasonCard(_ season: Season, step: String) -> some View {
        let ahead = season.lookingOutFor
        return HStack(alignment: .top, spacing: 14) {
            if !ahead.isEmpty { MilestoneMark(areas: [area], isAhead: true) }
            VStack(alignment: .leading, spacing: 4) {
                Text("\(season.title). \(season.span)").font(.lfCallout.weight(.medium)).foregroundStyle(.secondary)
                if !ahead.isEmpty {
                    Text(ahead).font(.lfTitle3.weight(.bold)).lineSpacing(3)
                    let under = season.mindset.isEmpty ? season.commitment : season.mindset
                    if !under.isEmpty { Text(under).font(.lfBody).lineSpacing(3) }
                } else if !season.commitment.isEmpty {
                    Text(season.commitment).font(.lfTitle3).lineSpacing(3)
                }
                if !step.isEmpty { Text("Next: \(step)").font(.lfCallout).foregroundStyle(.secondary) }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.lfCaption).foregroundStyle(.secondary)
        }
        .foregroundStyle(Theme.ink)
        .padding(18)
        .modifier(SoftFill())
        .contentShape(RoundedRectangle(cornerRadius: 18))
    }

    private func pages(_ title: String, _ notes: [Note]) -> some View {
        group(title) {
            ForEach(notes) { note in
                NavigationLink(value: LifeStop.log(.note(note))) { ThoughtRow(note: note) }
                    .buttonStyle(.plain)
            }
        }
    }

    private var lately: some View {
        group("Lately") {
            VStack(spacing: 0) {
                ForEach(touched.prefix(3)) { item in
                    NavigationLink(value: LifeStop.log(item)) {
                        LogRow(item: item)
                            .foregroundStyle(Theme.ink)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
            }
            Button("See all in Look back") { AppState.shared.openLog(area) }
                .buttonStyle(.outline)
                .padding(.top, 4)
        }
    }

    private var made: some View {
        group("Pages you've made") {
            ForEach(keptHere) { page in
                NavigationLink(value: LifeStop.page(page)) { PageCard(page: page) }
                    .buttonStyle(.plain)
            }
        }
    }

    /// What was made for this area, or for any area when it's one they added.
    /// What they haven't kept a page from comes first.
    private var ideas: [Activity] {
        let made = Activity.offered.filter { $0.area == area }
        let all = made.isEmpty ? Activity.offered.filter { $0.home == .any } : made
        let done = Set(kept.map(\.activityRaw))
        if needsMilestone {
            let next = all.filter { !done.contains($0.id) && $0.id != Activity.howIWantToFeel.id }
            return Array(([.howIWantToFeel] + next).prefix(beganOpen ? 1 : 2))
        }
        let ordered = all.filter { !done.contains($0.id) } + all.filter { done.contains($0.id) }
        return Array(ordered.prefix(beganOpen ? 1 : 2))
    }

    /// The season leans on this part and isn't heading for anything yet.
    private var needsMilestone: Bool {
        guard let season, season.areas.contains(area), season.lookingOutFor.trimmed.isEmpty else { return false }
        return SeasonHelp.reached(season, in: notes).isEmpty && !pages.contains { $0.activityRaw == Activity.howIWantToFeel.id && $0.startedAt >= season.startedAt }
    }

    private var activities: some View {
        section(beganOpen ? "If you want help finding it" : "Something to try") {
            if needsMilestone {
                Text("Your season doesn't have a declaration yet. “\(Activity.howIWantToFeel.title)” can help you find one.")
                    .font(.lfBody)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12, alignment: .top)],
                      alignment: .leading, spacing: 12) {
                ForEach(ideas) { activity in
                    Button { opened = ActivityStart(activity: activity) } label: { ActivityCard(activity: activity) }
                        .buttonStyle(.plain)
                }
            }
            if !beganOpen {
                NavigationLink("All activities", value: LifeStop.activities)
                    .buttonStyle(.outline)
                    .padding(.top, 4)
            }
        }
    }

    /// Smaller than a section, for what's inside So far.
    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).eyebrow().padding(.bottom, 2)
            content()
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.lfTitle3.weight(.bold)).padding(.bottom, 2).accessibilityAddTraits(.isHeader)
            content()
        }
    }
}
