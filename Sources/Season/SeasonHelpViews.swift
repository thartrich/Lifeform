import SwiftData
import SwiftUI

/// The season's milestone: ahead, or marked once it happened. It has no date,
/// and Lifeform never works out how near it is.
struct SeasonAhead: View {
    let season: Season
    let notes: [Note]

    @State private var naming = false
    @State private var marking = false

    private var reached: [Note] { SeasonHelp.reached(season, in: notes) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !season.lookingOutFor.isEmpty || reached.isEmpty {
                Text("Milestone ahead").eyebrow()
                Group { if season.lookingOutFor.isEmpty { unnamed } else { ahead } }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .modifier(SoftFill())
            }
            if !reached.isEmpty {
                Text("Your milestone").eyebrow()
                MilestoneList(notes: reached)
            }
        }
        .sheet(isPresented: $naming) { NameSeasonMilestoneView(season: season) }
        .sheet(isPresented: $marking) { MarkMilestoneView(season: season) }
    }

    private var ahead: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                MilestoneMark(isAhead: true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(season.lookingOutFor).font(.lfTitle3.weight(.bold)).lineSpacing(3).textSelection(.enabled)
                    Text("No date. You'll know when it's true.").font(.lfCallout).foregroundStyle(.secondary)
                }
            }
            WrapLayout(spacing: 10) {
                Button("It's here") { marking = true }.buttonStyle(OutlineButtonStyle(isSmall: true))
                Button("Say it differently") { naming = true }.buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        }
    }

    private var unnamed: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("How do you want to feel by the end of this season?").font(.lfTitle3).lineSpacing(3)
            Button("Say it in your words") { naming = true }.buttonStyle(OutlineButtonStyle(isSmall: true))
        }
    }
}

/// The question behind a season's milestone. One the last season closed
/// without can come along.
struct SeasonMilestoneField: View {
    @Binding var words: String
    var carried = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LineField(label: "How do you want to feel by the end?", prompt: "In your own words, or leave it for later", text: $words)
            Text("This is your season's milestone. It has no date, and it shows on the parts of life it's for.")
                .font(.lfCallout)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
            if !carried.isEmpty, words.trimmed.isEmpty {
                Text("From last season: “\(carried)”").font(.lfCallout).lineSpacing(3)
                Button("Bring it along") { words = carried }.buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        }
    }
}

struct NameSeasonMilestoneView: View {
    let season: Season

    @Environment(\.modelContext) private var context
    @Query private var seasons: [Season]
    @State private var words: String

    init(season: Season) {
        self.season = season
        _words = State(initialValue: season.lookingOutFor)
    }

    var body: some View {
        // Left empty, the season heads for nothing in particular.
        EditorSheet(title: "Milestone ahead", canSave: !words.trimmed.isEmpty || !season.lookingOutFor.isEmpty) {
            season.lookingOutFor = words.trimmed
            try? context.save()
        } content: {
            SeasonMilestoneField(words: $words, carried: SeasonHelp.carried(from: seasons))
        }
    }
}

/// What helps with the season, under the part of life it belongs to.
struct SeasonHelpList: View {
    let season: Season
    let notes: [Note]
    let pages: [WorkbookPage]
    let add: () -> Void

    private var helping: [Note] { SeasonHelp.notes(for: season, in: notes) }
    private var worked: [WorkbookPage] { SeasonHelp.pages(for: season, in: pages) }

    private func area(of page: WorkbookPage) -> String? {
        SeasonHelp.part(of: [page.activity.area].compactMap { $0 }, in: season)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("What helps you get there").eyebrow()
            ForEach(season.areas, id: \.self) { area in
                VStack(alignment: .leading, spacing: 10) {
                    part(area)
                    rows(helping.filter { SeasonHelp.part(of: $0.areas, in: season) == area },
                         worked.filter { self.area(of: $0) == area })
                }
            }
            let loose = helping.filter { SeasonHelp.part(of: $0.areas, in: season) == nil }
            let looseWork = worked.filter { area(of: $0) == nil }
            if !loose.isEmpty || !looseWork.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    if !season.areas.isEmpty { Text("For any part").font(.lfBodyMedium) }
                    rows(loose, looseWork)
                }
            }
            if helping.isEmpty, worked.isEmpty {
                Text("The pages, habits and activities you choose will show here.")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
            }
            Button("Add something that helps", action: add).buttonStyle(OutlineButtonStyle(isSmall: true))
        }
    }

    /// Opens the part's page.
    private func part(_ area: String) -> some View {
        let line = LifeLines.shared.line(for: area).trimmed
        return Button { AppState.shared.openLife(area) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    AreaName(area: area)
                    Text(line.isEmpty ? "Open for now" : line)
                        .font(.lfCallout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                        .padding(.leading, 21)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.lfCaption).foregroundStyle(.secondary)
            }
            .foregroundStyle(Theme.ink)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens its page")
    }

    @ViewBuilder
    private func rows(_ notes: [Note], _ pages: [WorkbookPage]) -> some View {
        ForEach(notes) { note in
            NavigationLink(value: LifeStop.log(.note(note))) { ThoughtRow(note: note) }.buttonStyle(.plain)
        }
        ForEach(pages) { HelpingPage(page: $0) }
    }
}

/// An activity that helps. One that's begun is picked up again, and one that's
/// kept opens to reread.
struct HelpingPage: View {
    let page: WorkbookPage
    @State private var opened: ActivityStart?

    var body: some View {
        if page.keptAt == nil {
            Button { opened = ActivityStart(activity: page.activity, page: page) } label: { PageCard(page: page) }
                .buttonStyle(.plain)
                .accessibilityHint("Pick it up again")
                .sheet(item: $opened) { ActivityView(start: $0) }
        } else {
            NavigationLink(value: LifeStop.page(page)) { PageCard(page: page) }.buttonStyle(.plain)
        }
    }
}

/// On a page, to say it helps with the season.
struct HelpsSwitch: View {
    let season: Season
    let helper: any SeasonHelper

    @Environment(\.modelContext) private var context

    var body: some View {
        Toggle(isOn: Binding { helper.helps(season) } set: { isOn in
            helper.setHelps(isOn, season)
            try? context.save()
        }) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Helps with this season").font(.lfBodyMedium)
                Text(season.lookingOutFor.isEmpty ? season.title : season.lookingOutFor)
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        .padding(18)
        .modifier(SoftFill())
    }
}

/// Says what helps: something new, what's already there, or an activity.
struct AddHelpView: View {
    let season: Season
    /// Called with an activity to open once this has closed.
    let start: (Activity) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Note.createdAt, order: .reverse) private var notes: [Note]
    @Query(sort: \WorkbookPage.updatedAt, order: .reverse) private var pages: [WorkbookPage]
    @State private var words = ""
    @State private var areas: [String]
    /// What they changed here. It's kept when they save.
    @State private var noteChoices: [String: Bool] = [:]
    @State private var pageChoices: [PersistentIdentifier: Bool] = [:]

    init(season: Season, start: @escaping (Activity) -> Void) {
        self.season = season
        self.start = start
        _areas = State(initialValue: Array(season.areas.prefix(1)))
    }

    private var offeredNotes: [Note] { notes.filter { SeasonHelp.canHelp($0, season) && !$0.key.isEmpty } }
    private var offeredPages: [WorkbookPage] {
        pages.filter { page in
            page.helps(season) || page.activity.area.map(season.areas.contains) ?? true
        }
    }
    /// Made for the season's parts first, then ones for any part.
    private var ideas: [Activity] {
        let own = Activity.offered.filter { $0.area.map(season.areas.contains) ?? false }
        let any = Activity.offered.filter { $0.home == .any }
        return Array((own + any).prefix(4))
    }

    var body: some View {
        EditorSheet(title: "What helps", canSave: true, save: save) {
            VStack(alignment: .leading, spacing: 32) {
                VStack(alignment: .leading, spacing: 14) {
                    LineField(label: "Something new", prompt: "Something you'd like to do, change or try", text: $words)
                    if !words.trimmed.isEmpty {
                        Text("Which part of life is it for?").font(.lfCallout).foregroundStyle(.secondary)
                        AreaPicker(selection: $areas, first: season.areas, isSingle: true)
                    }
                }
                if !offeredNotes.isEmpty || !offeredPages.isEmpty { already }
                VStack(alignment: .leading, spacing: 12) {
                    Text("Or start an activity").eyebrow()
                    ForEach(ideas) { activity in
                        Button {
                            save()
                            start(activity)
                            dismiss()
                        } label: {
                            ActivityCard(activity: activity)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var already: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Already here").eyebrow()
            CardGroup {
                ForEach(offeredNotes) { note in
                    choice(note.text, note.areas, isOn: Binding { noteChoices[note.key] ?? note.helps(season) } set: { noteChoices[note.key] = $0 })
                }
                ForEach(offeredPages) { page in
                    choice(page.activity.title, [page.activity.area].compactMap { $0 },
                           isOn: Binding { pageChoices[page.persistentModelID] ?? page.helps(season) } set: { pageChoices[page.persistentModelID] = $0 })
                }
            }
        }
    }

    private func choice(_ words: String, _ areas: [String], isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 3) {
                Text(words).font(.lfBodyMedium).lineLimit(2)
                let names = AreaStore.shared.names(of: areas)
                if !names.isEmpty { Text(names).font(.lfCallout).foregroundStyle(.secondary) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        .padding(.vertical, 12)
    }

    private func save() {
        for note in offeredNotes { if let helps = noteChoices[note.key] { note.setHelps(helps, season) } }
        for page in offeredPages { if let helps = pageChoices[page.persistentModelID] { page.setHelps(helps, season) } }
        if !words.trimmed.isEmpty {
            let note = Note(words.trimmed)
            note.areas = areas
            note.keepGoing()
            note.setHelps(true, season)
            context.insert(note)
        }
        try? context.save()
    }
}
