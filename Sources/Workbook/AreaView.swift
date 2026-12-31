import SwiftData
import SwiftUI

/// One part of a life: its line, the days that touched it and what was made
/// for it. A section appears once there's something to put in it.
struct AreaView: View {
    let area: String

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

    init(area: String) {
        self.area = area
        _beganOpen = State(initialValue: LifeLines.shared.line(for: area).trimmed.isEmpty)
    }

    private var name: String { areas.name(of: area) }
    private var season: Season? { seasons.first { $0.endedAt == nil } }
    private var touched: [LogItem] { LogItem.all(entries, notes.filter { !$0.isUnderway && !$0.isResting && !$0.isMilestone }).filter { $0.areas.contains(area) } }
    /// The commitment's page, which This season already shows.
    private var promise: Note? {
        guard let season, season.areas.contains(area) else { return nil }
        return SeasonPage.page(of: season, in: notes)
    }
    private var underway: [Note] { notes.filter { $0.isUnderway && $0.areas.contains(area) && $0.key != promise?.key } }
    private var milestones: [Note] { notes.filter { $0.isMilestone && $0.areas.contains(area) }.sorted { $0.day > $1.day } }
    private var yours: [Note] { notes.filter { !$0.yours.isEmpty && $0.areas.contains(area) } }
    private var resting: [Note] { notes.filter { $0.isResting && $0.areas.contains(area) } }
    private var kept: [WorkbookPage] { pages.filter { $0.keptAt != nil && $0.activity.area == area } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                Text(name).font(.lfDisplay).foregroundStyle(Theme.area(area).label)
                VStack(spacing: 24) {
                    LifeWheel(lit: area).frame(maxWidth: 300)
                    ClosenessSlider(area: area)
                }
                .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: 14) {
                    if beganOpen {
                        Text("What do you want this part of your life to be?")
                            .font(.lfTitle3)
                            .lineSpacing(3)
                    }
                    line
                }
                if let season { thisSeason(season) }
                if !milestones.isEmpty { marked }
                if !yours.isEmpty { YoursNow(notes: yours, opens: true) }
                if !underway.isEmpty { pages("Under way", underway) }
                if Together.shared.isAvailable { together }
                if !touched.isEmpty { lately }
                if !resting.isEmpty { pages("Resting", resting) }
                if !kept.isEmpty { workbook }
                if !ideas.isEmpty { activities }
            }
            .column()
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(Paper())
        .navigationTitle(name)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Rename", systemImage: "pencil") {
                    newName = name
                    renaming = true
                }
                .help("Rename this area")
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
        .modifier(DesignTogether(isPresented: $designing, areas: [area]))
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

    /// Nothing for an area that's neither chosen nor resting.
    @ViewBuilder
    private func thisSeason(_ season: Season) -> some View {
        if season.areas.contains(area) {
            section("This season") {
                Group {
                    if let promise {
                        NavigationLink(value: LifeStop.log(.note(promise))) { seasonCard(season, step: promise.step) }
                    } else {
                        Button { AppState.shared.section = .season } label: { seasonCard(season, step: "") }
                    }
                }
                .buttonStyle(.plain)
            }
        } else if season.resting.contains(area) {
            section("This season") {
                Text("Resting, because you chose to let it.").font(.lfBody)
                Button("Bring it back") {
                    season.resting.removeAll { $0 == area }
                    try? context.save()
                }
                .buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        }
    }

    /// A short list. The petal doesn't fill by itself, because how close this
    /// part of life feels is only the person's to say.
    private var marked: some View {
        section("Milestones") {
            MilestoneList(notes: Array(milestones.prefix(3)), showsArea: false)
            if milestones.count > 3 {
                Button("See all in Log") { AppState.shared.openLog(area, milestones: true) }
                    .buttonStyle(.outline)
                    .padding(.top, 4)
            }
        }
    }

    private func seasonCard(_ season: Season, step: String) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(season.commitment.isEmpty ? season.title : season.commitment)
                    .font(.lfTitle3)
                    .lineSpacing(3)
                Text(season.commitment.isEmpty ? season.span : season.title)
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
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
        section(title) {
            ForEach(notes) { note in
                NavigationLink(value: LifeStop.log(.note(note))) { ThoughtRow(note: note) }
                    .buttonStyle(.plain)
            }
        }
    }

    /// Someone joins one page here, never the area itself.
    private var together: some View {
        section("Together") {
            ForEach(Together.shared.pages(in: area)) { page in
                NavigationLink(value: LifeStop.joint(page.key)) { JointRow(page: page) }
                    .buttonStyle(.plain)
            }
            Button("Design something together") { designing = true }.buttonStyle(OutlineButtonStyle(isSmall: true))
        }
    }

    private var lately: some View {
        section("Lately") {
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
            Button("See all in Log") { AppState.shared.openLog(area) }
                .buttonStyle(.outline)
                .padding(.top, 4)
        }
    }

    private var workbook: some View {
        section("From your workbook") {
            ForEach(kept) { page in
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
        let ordered = all.filter { !done.contains($0.id) } + all.filter { done.contains($0.id) }
        return Array(ordered.prefix(beganOpen ? 1 : 2))
    }

    private var activities: some View {
        section(beganOpen ? "If you want help finding it" : "Something to try") {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12, alignment: .top)],
                      alignment: .leading, spacing: 12) {
                ForEach(ideas) { activity in
                    Button { opened = ActivityStart(activity: activity) } label: { ActivityCard(activity: activity) }
                        .buttonStyle(.plain)
                }
            }
            if !beganOpen {
                Button("More in Workbook") { AppState.shared.openWorkbook(area) }
                    .buttonStyle(.outline)
                    .padding(.top, 4)
            }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).eyebrow().padding(.bottom, 2)
            content()
        }
    }
}
