import SwiftData
import SwiftUI

/// The season someone is in, its one commitment, and what they live by.
struct SeasonView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Season.startedAt, order: .reverse) private var seasons: [Season]
    @Query private var notes: [Note]
    @AppStorage(SettingsKey.values) private var values = ""

    @State private var editing: SeasonSheet?
    @State private var closing: Season?

    private var season: Season? { seasons.first { $0.endedAt == nil } }
    private var past: [Season] { seasons.filter { $0.endedAt != nil } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    if let season { current(season) } else { noSeason }
                    principles
                    if !past.isEmpty { pastSeasons }
                }
                .column()
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .background(Paper())
            .navigationTitle("Season")
            // A milestone leads to its page here, too.
            .navigationDestination(for: LifeStop.self) { LifeStopView(stop: $0) }
        }
        .sheet(item: $closing) { SeasonCloseView(season: $0) }
        .sheet(item: $editing) { sheet in
            switch sheet {
            case .new: SeasonEditor(season: nil)
            case .edit: SeasonEditor(season: season)
            case .form: if let season { FormChangeView(season: season) }
            case .values: ValuesEditor()
            }
        }
    }

    private var noSeason: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Name this season.").font(.lfDisplay)
            Text("A season is a time in your life, not a date on the calendar. It holds one commitment.")
                .font(.lfCallout)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
            Button("Begin a season") { editing = .new }
                .buttonStyle(.ink)
        }
    }

    private func current(_ season: Season) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 10) {
                Text(season.title).font(.lfDisplay)
                Text(season.span).font(.lfCallout).foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("Commitment").eyebrow()
                Text(season.commitment.isEmpty ? "Not named yet" : season.commitment)
                    .font(.lfTitle3)
                    .lineSpacing(3)
                    .foregroundStyle(season.commitment.isEmpty ? .secondary : .primary)
                    .textSelection(.enabled)
                let serves = PrincipleStore.shared.principle(id: season.servesPrincipleID)
                if serves != nil || !season.smallest.isEmpty || !season.motive.isEmpty {
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
                if !season.motive.isEmpty { fact("Why I want it", season.motive) }
                if let serves { fact("Serves", serves.title) }
                if !season.smallest.isEmpty { fact("Still counts", season.smallest) }
                if let page = SeasonPage.page(of: season, in: notes) { pageLink(page) }
            }
            .card()

            seasonAreas(season)

            HStack(spacing: 10) {
                if !season.commitment.isEmpty {
                    Button("Change its form") { editing = .form }.buttonStyle(.outline)
                }
                Button("Edit") { editing = .edit }.buttonStyle(.outline)
            }

            if !season.changes.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    Text("How it has changed").eyebrow()
                    ForEach(season.changes.reversed(), id: \.self) { change in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(change.date.formatted(.dateTime.month(.wide).day()))
                                .font(.lfCaption)
                                .foregroundStyle(.secondary)
                            Text("From “\(change.from)” to “\(change.to)”").font(.lfBody).lineSpacing(3)
                            if !change.reason.isEmpty {
                                Text(change.reason).font(.lfCallout).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            Button("Close this season…") { closing = season }
                .buttonStyle(.plain)
                .font(.lfCallout)
                .foregroundStyle(Theme.tealLabel)
        }
    }

    /// The commitment's own page, with its next small step.
    private func pageLink(_ page: Note) -> some View {
        Button { AppState.shared.openPage(page) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Next small step").foregroundStyle(.secondary)
                    Text(page.step.isEmpty ? "Not yet. Pick it up on its page" : page.step)
                        .fontWeight(.medium)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.lfCaption).foregroundStyle(.secondary)
            }
            .font(.lfCallout)
            .foregroundStyle(Theme.ink)
            .padding(.top, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the commitment's page")
    }

    /// What the commitment is for and what rests. Each opens the area's page.
    @ViewBuilder
    private func seasonAreas(_ season: Season) -> some View {
        if season.areas.isEmpty {
            Button("Choose the parts of life it's for") { editing = .edit }
                .buttonStyle(.plain)
                .font(.lfCallout)
                .foregroundStyle(Theme.tealLabel)
        } else {
            areaRows("It's for", season.areas) { area in
                let line = LifeLines.shared.line(for: area).trimmed
                return line.isEmpty ? "Open for now" : line
            }
        }
        if !season.resting.isEmpty {
            areaRows("Resting for now", season.resting, isHollow: true) { _ in "Back when you say" }
        }
    }

    private func areaRows(_ title: String, _ areas: [String], isHollow: Bool = false,
                          detail: @escaping (String) -> String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).eyebrow()
            CardGroup {
                ForEach(areas, id: \.self) { area in
                    Button { AppState.shared.openLife(area) } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 3) {
                                AreaName(area: area, isHollow: isHollow)
                                Text(detail(area))
                                    .font(.lfCallout)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.leading)
                                    .padding(.leading, 21)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.lfCaption).foregroundStyle(.secondary)
                        }
                        .foregroundStyle(Theme.ink)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.top, 4)
    }

    private func fact(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).foregroundStyle(.secondary)
            Spacer(minLength: 16)
            Text(value).fontWeight(.medium).multilineTextAlignment(.trailing)
        }
        .font(.lfCallout)
    }

    private var principles: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("What I live by").eyebrow()
            Button { editing = .values } label: {
                Text(values.isEmpty ? "Say what you value, in a sentence or two." : values)
                    .font(.lfBody)
                    .lineSpacing(4)
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(values.isEmpty ? .secondary : .primary)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Edits what you value")
            if PrincipleStore.shared.all.isEmpty {
                NavigationLink("Add principles") { PrincipleAddView() }
                    .buttonStyle(.outline)
            } else {
                PrincipleCards()
                NavigationLink("Edit principles") { PrincipleListView() }
                    .buttonStyle(.outline)
            }
        }
    }

    private var pastSeasons: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Past seasons").eyebrow()
            ForEach(past) { season in
                NavigationLink { PastSeasonView(season: season) } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(season.title).font(.lfTitle3)
                            if !season.commitment.isEmpty { Text(season.commitment).font(.lfBody) }
                            HStack(spacing: 10) {
                                Text(season.span).font(.lfCaption).foregroundStyle(.secondary)
                                AreaDots(areas: season.areas)
                            }
                        }
                        .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.lfCaption).foregroundStyle(.secondary)
                    }
                    .foregroundStyle(Theme.ink)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private enum SeasonSheet: String, Identifiable {
    case new, edit, form, values
    var id: String { rawValue }
}

/// What someone is writing before it becomes a season.
struct SeasonDraft {
    var name = ""
    var roughEnd = ""
    var commitment = ""
    var motive = ""
    var smallest = ""
    var servesPrincipleID = ""
    /// An area is one or the other, so choosing it here takes it from there.
    var areas: [String] = [] {
        didSet { if resting.contains(where: areas.contains) { resting.removeAll(where: areas.contains) } }
    }
    var resting: [String] = [] {
        didSet { if areas.contains(where: resting.contains) { areas.removeAll(where: resting.contains) } }
    }

    init() {}

    init(_ season: Season) {
        name = season.name
        roughEnd = season.roughEnd
        commitment = season.commitment
        motive = season.motive
        smallest = season.smallest
        servesPrincipleID = season.servesPrincipleID
        areas = season.areas
        resting = season.resting
    }

    var isEmpty: Bool { name.trimmed.isEmpty && commitment.trimmed.isEmpty }

    func apply(to season: Season) {
        season.name = name.trimmed
        season.roughEnd = roughEnd.trimmed
        season.commitment = commitment.trimmed
        season.motive = motive.trimmed
        season.smallest = smallest.trimmed
        season.servesPrincipleID = servesPrincipleID
        season.areas = areas
        season.resting = resting
    }

    func makeSeason() -> Season {
        let season = Season(name: name.trimmed)
        apply(to: season)
        return season
    }
}

/// The questions behind a season. Used at the start and whenever it's edited.
struct SeasonFields: View {
    @Binding var draft: SeasonDraft
    /// Left out of the first setup, where there's enough to answer already.
    var asksWhatRests = true

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            LineField(label: "What would you call this season?", prompt: "A few words", text: $draft.name)
            LineField(label: "Roughly when might it end?", prompt: "A month or two is precise enough", text: $draft.roughEnd)
            LineField(label: "What one thing will you commit to?", prompt: "In your own words", text: $draft.commitment)
            VStack(alignment: .leading, spacing: 10) {
                Text("Which parts of your life is it for?").font(.lfBodyMedium)
                AreaPicker(selection: $draft.areas)
            }
            LineField(label: "What makes you want this?", prompt: "For the doing of it, for what it brings, or both", text: $draft.motive)
            LineField(label: "What's the smallest version that still counts?", prompt: "For the hard days", text: $draft.smallest)
            ServesPicker(principleID: $draft.servesPrincipleID)
            if asksWhatRests {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Is there a part that can rest for now?").font(.lfBodyMedium)
                    AreaPicker(selection: $draft.resting)
                    Text("Only until you say. Its page and everything in it stay.")
                        .font(.lfCallout)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct SeasonEditor: View {
    /// nil when beginning a new one.
    let season: Season?

    @Environment(\.modelContext) private var context
    @State private var draft: SeasonDraft

    init(season: Season?) {
        self.season = season
        _draft = State(initialValue: season.map(SeasonDraft.init) ?? SeasonDraft())
    }

    var body: some View {
        EditorSheet(title: season == nil ? "New season" : "Season", canSave: !draft.isEmpty) {
            if let season { draft.apply(to: season) } else { context.insert(draft.makeSeason()) }
            SeasonPage.connect(context)
        } content: {
            SeasonFields(draft: $draft)
        }
    }
}

/// Keep the commitment, change its form.
struct FormChangeView: View {
    let season: Season
    let saved: () -> Void

    @Environment(\.modelContext) private var context
    @State private var form = ""
    @State private var reason: String

    init(season: Season, reason: String = "", saved: @escaping () -> Void = {}) {
        self.season = season
        self.saved = saved
        _reason = State(initialValue: reason)
    }

    var body: some View {
        EditorSheet(title: "Change its form", canSave: !form.trimmed.isEmpty) {
            season.changes.append(FormChange(date: Date(), from: season.commitment, to: form.trimmed, reason: reason.trimmed))
            season.commitment = form.trimmed
            SeasonPage.connect(context)
            saved()
        } content: {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("For now").eyebrow()
                    Text(season.commitment).font(.lfTitle3).lineSpacing(3)
                }
                if !season.motive.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Why you wanted it").eyebrow()
                        Text(season.motive).font(.lfBody).lineSpacing(3)
                    }
                }
                LineField(label: "What form fits better?", prompt: "In your own words", text: $form)
                LineField(label: "What made you change it?", prompt: "Optional", text: $reason)
            }
        }
    }
}

struct ValuesEditor: View {
    @AppStorage(SettingsKey.values) private var values = ""
    @State private var text = UserDefaults.standard.string(forKey: SettingsKey.values) ?? ""

    var body: some View {
        EditorSheet(title: "What I value", canSave: true) {
            values = text.trimmed
        } content: {
            LineField(label: "What do you value?", prompt: "A sentence or two", text: $text)
        }
    }
}

/// A small sheet with Cancel and Save.
struct EditorSheet<Content: View>: View {
    let title: String
    let saveTitle: String
    let canSave: Bool
    let save: () -> Void
    @ViewBuilder let content: Content

    @Environment(\.dismiss) private var dismiss

    init(title: String, saveTitle: String = "Save", canSave: Bool, save: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.title = title
        self.saveTitle = saveTitle
        self.canSave = canSave
        self.save = save
        self.content = content()
    }

    private var form: some View {
        ScrollView {
            content.column()
        }
        .modifier(ScreenBars(title) {
            SaveButton(title: saveTitle, canSave: canSave) {
                save()
                dismiss()
            }
        })
    }

    var body: some View {
        Group {
            #if os(macOS)
            form
            #else
            NavigationStack {
                form
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { dismiss() }
                        }
                    }
            }
            #endif
        }
        .environment(\.screenHost, .sheet)
        .tint(Theme.tealLabel)
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 520)
        #endif
    }
}
