import SwiftData
import SwiftUI

/// The season someone is in: how they want to feel, what they carry and how
/// it's been feeling. It opens from the top of
/// My designed life, and from its line on Today.
struct SeasonView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Season.startedAt, order: .reverse) private var seasons: [Season]
    @Query private var notes: [Note]
    @Query(sort: \WorkbookPage.updatedAt, order: .reverse) private var pages: [WorkbookPage]

    @State private var editing: SeasonSheet?
    @State private var closing: Season?
    @State private var adding: Season?
    /// Chosen in the sheet, to open once that has closed.
    @State private var chosen: Activity?
    @State private var opened: ActivityStart?
    @State private var showsMore = false
    @State private var isFeeling = false
    @State private var showsCare = false
    @State private var lookingBack: Season?
    @State private var sharing: Season?

    private var season: Season? { seasons.first { $0.isOpen } }
    private var resting: [Season] { seasons.filter(\.isResting) }
    private var past: [Season] { seasons.filter { $0.endedAt != nil } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                if let season { current(season) } else { noSeason }
                if !resting.isEmpty { list("Resting", resting) }
                if !past.isEmpty { list("Past seasons", past) }
            }
            .column()
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(Paper())
        .navigationTitle("Season")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .sheet(item: $closing) { SeasonCloseView(season: $0) }
        .sheet(item: $adding, onDismiss: {
            if let chosen, let season { opened = ActivityStart(activity: chosen, season: season) }
            chosen = nil
        }) { AddHelpView(season: $0) { chosen = $0 } }
        .sheet(item: $opened) { ActivityView(start: $0) }
        .sheet(item: $editing) { sheet in
            switch sheet {
            case .new: SeasonEditor(season: nil)
            case .edit: SeasonEditor(season: season)
            case .form: if let season { FormChangeView(season: season) }
            case .mindset: if let season { MindsetView(season: season) }
            case .habit: if let season { SeasonHabitView(season: season) }
            }
        }
        .sheet(item: $lookingBack) { SeasonWeekView(season: $0) }
        .sheet(item: $sharing) { ShareSeasonView(season: $0) }
    }

    private var noSeason: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("What season are you in?").font(.lfDisplay)
            Text("A season is what you're working on in one part of your life for this time, from a few months to a year. It holds how you want to feel, a line to carry and one tiny thing to do.")
                .font(.lfCallout)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
            Button("Begin a season") { editing = .new }
                .buttonStyle(.ink)
        }
    }

    private func current(_ season: Season) -> some View {
        VStack(alignment: .leading, spacing: 32) {
            VStack(alignment: .leading, spacing: 10) {
                if let home = season.home { AreaName(area: home) }
                Text(season.title).font(.lfDisplay).foregroundStyle(season.home.map { Theme.area($0).label } ?? Theme.ink)
                Text(season.span).font(.lfCallout).foregroundStyle(.secondary)
            }

            SeasonAhead(season: season, notes: notes)
            carrying(season)
            LivesOut(season: season)
            feeling(season)
            moments(season)
            if !season.commitment.isEmpty { commitment(season) }

            DisclosureGroup(isExpanded: $showsMore) {
                more(season).padding(.top, 20)
            } label: {
                Text("More about this season").font(.lfBodyMedium)
            }
            .tint(Theme.tealLabel)

            VStack(alignment: .leading, spacing: 18) {
                WrapLayout(spacing: 10) {
                    Button("Edit the season") { editing = .edit }.buttonStyle(OutlineButtonStyle(isSmall: true))
                    Button("Share a card…") { sharing = season }.buttonStyle(OutlineButtonStyle(isSmall: true))
                }
                Text("Has something else come up?").font(.lfBodyMedium).padding(.top, 8)
                Text("Something small can have its own page, and this season stays. If it's bigger, let this one rest, just as it is, and begin another. Or close it, if it's done.")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
                WrapLayout(spacing: 10) {
                    Button("Let it rest") { withAnimation { SeasonPage.rest(season, context) } }.buttonStyle(OutlineButtonStyle(isSmall: true))
                    Button("Close this season…") { closing = season }.buttonStyle(OutlineButtonStyle(isSmall: true))
                }
            }
        }
    }

    /// What they carry through it: the mindset and the tiny habit.
    private func carrying(_ season: Season) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What you carry").eyebrow()
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Mindset").font(.lfCaption).foregroundStyle(.secondary)
                    if season.mindset.isEmpty {
                        Text("What would help you to hear on a hard day?").font(.lfBody).lineSpacing(3).foregroundStyle(.secondary)
                    } else {
                        Text(season.mindset).font(.lfTitle3).lineSpacing(3).textSelection(.enabled)
                    }
                    Button(season.mindset.isEmpty ? "Say it in your words" : "Say it differently") { editing = .mindset }
                        .buttonStyle(OutlineButtonStyle(isSmall: true))
                }
                Rectangle().fill(Theme.line).frame(height: 1)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Micro habit").font(.lfCaption).foregroundStyle(.secondary)
                    if let page = SeasonHelp.habit(of: season, in: notes), let habit = page.habit {
                        NavigationLink(value: LifeStop.log(.note(page))) {
                            HStack(spacing: 12) {
                                Text(habit.words).font(.lfBodyMedium).lineSpacing(3).multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.lfCaption).foregroundStyle(.secondary)
                            }
                            .foregroundStyle(Theme.ink)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Opens its page")
                    } else {
                        Text("One tiny thing, after a moment your day already has.").font(.lfBody).lineSpacing(3).foregroundStyle(.secondary)
                        Button("Choose one") { editing = .habit }.buttonStyle(OutlineButtonStyle(isSmall: true))
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(SoftFill())
        }
    }

    private func feeling(_ season: Season) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("How it's been feeling").eyebrow()
            if showsCare { CareCard { showsCare = false } }
            if isFeeling {
                FeelingPrompt(season: season, question: "How do you feel right now?") { care in
                    withAnimation { isFeeling = false }
                    showsCare = care
                }
                .padding(18)
                .modifier(SoftFill())
            } else {
                if season.felt.isEmpty {
                    Text("Your words will gather here, whether or not you did anything that day.")
                        .font(.lfCallout)
                        .foregroundStyle(.secondary)
                        .lineSpacing(3)
                } else {
                    FeltList(season: season)
                }
                WrapLayout(spacing: 10) {
                    Button("Say how I feel") { withAnimation { isFeeling = true } }.buttonStyle(OutlineButtonStyle(isSmall: true))
                    Button("Look back on the week") { lookingBack = season }.buttonStyle(OutlineButtonStyle(isSmall: true))
                }
            }
        }
    }

    /// Small things along the way: ones they're looking out for, and ones they marked.
    @ViewBuilder
    private func moments(_ season: Season) -> some View {
        let ahead = notes.filter { $0.isUnderway && !$0.lookingOutFor.isEmpty && ($0.helps(season) || $0.key == season.pageKey) }
        let marked = SeasonStory.milestones(of: season, in: notes).filter { !$0.isMilestone(of: season) }
        if !ahead.isEmpty || !marked.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Moments").eyebrow()
                ForEach(ahead) { page in
                    NavigationLink(value: LifeStop.log(.note(page))) {
                        HStack(alignment: .top, spacing: 12) {
                            MilestoneMark(areas: page.areas, isAhead: true)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Looking out for").font(.lfCaption).foregroundStyle(.secondary)
                                Text(page.lookingOutFor).font(.lfBodyMedium).lineSpacing(3)
                            }
                            .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(Theme.ink)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                if !marked.isEmpty { MilestoneList(notes: marked) }
            }
        }
    }

    private func commitment(_ season: Season) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Commitment").eyebrow()
            Text(season.commitment).font(.lfTitle3).lineSpacing(3).textSelection(.enabled)
            if !season.smallest.isEmpty || !season.motive.isEmpty {
                Rectangle().fill(Theme.line).frame(height: 1)
            }
            if !season.motive.isEmpty { fact("Why I want it", season.motive) }
            if !season.smallest.isEmpty { fact("Still counts", season.smallest) }
            if let page = SeasonPage.page(of: season, in: notes) { pageLink(page) }
            Button("Change its form") { editing = .form }.buttonStyle(OutlineButtonStyle(isSmall: true)).padding(.top, 4)
        }
        .card()
    }

    private func more(_ season: Season) -> some View {
        VStack(alignment: .leading, spacing: 28) {
            seasonAreas(season)
            if !season.lastFelt.isEmpty { Quoted(words: season.lastFelt, note: "When you last felt a bit like that") }
            if !season.reworded.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    Text("How you've said it before").eyebrow()
                    ForEach(season.reworded.reversed(), id: \.self) { said in
                        Quoted(words: said.words, note: (said.kind == .declaration ? "Declaration" : "Mindset") + ", until " + said.date.formatted(.dateTime.month(.wide).day()))
                    }
                }
            }
            if !season.changes.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    Text("How the commitment has changed").eyebrow()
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
            if season.commitment.isEmpty {
                Button("Add a commitment") { editing = .edit }.buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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

    /// What the season is for, with what helps in each part, and what rests. Each opens the area's page.
    @ViewBuilder
    private func seasonAreas(_ season: Season) -> some View {
        if season.areas.isEmpty {
            Button("Choose the parts of life it's for") { editing = .edit }
                .buttonStyle(.plain)
                .font(.lfCallout)
                .foregroundStyle(Theme.tealLabel)
        }
        SeasonHelpList(season: season, notes: notes, pages: pages) { adding = season }
            .padding(.top, 4)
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

    private func list(_ title: String, _ seasons: [Season]) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title).eyebrow()
            ForEach(seasons) { season in
                NavigationLink(value: LifeStop.season(season)) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(season.title).font(.lfTitle3)
                            let words = season.lookingOutFor.isEmpty ? season.commitment : season.lookingOutFor
                            if !words.isEmpty { Text(words).font(.lfBody) }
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
    case new, edit, form, mindset, habit
    var id: String { rawValue }
}

/// What someone is writing before it becomes a season.
struct SeasonDraft {
    var name = ""
    var roughEnd = ""
    var lookingOutFor = ""
    var mindset = ""
    var lastFelt = ""
    var principleIDs: [String] = []
    /// Kept only when a season begins, or on its own screen later.
    var habit = HabitDraft()
    var feltToday = ""
    // The commitment and what goes with it are there for anyone who wants one.
    var commitment = ""
    var motive = ""
    var smallest = ""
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
        lookingOutFor = season.lookingOutFor
        mindset = season.mindset
        lastFelt = season.lastFelt
        principleIDs = season.principleIDs
        commitment = season.commitment
        motive = season.motive
        smallest = season.smallest
        areas = season.areas
        resting = season.resting
    }

    var isEmpty: Bool {
        [name, commitment, lookingOutFor, mindset, feltToday].allSatisfy(\.trimmed.isEmpty) && !habit.isWhole && habit.plan != .carry
    }

    var needsCare: Bool {
        [name, lookingOutFor, mindset, lastFelt, feltToday, commitment, motive, habit.words].contains { Care.isNeeded(for: $0) }
    }

    func apply(to season: Season) {
        season.name = name.trimmed
        season.roughEnd = roughEnd.trimmed
        season.say(.declaration, lookingOutFor)
        season.say(.mindset, mindset)
        season.lastFelt = lastFelt.trimmed
        season.principleIDs = principleIDs
        season.commitment = commitment.trimmed
        season.motive = motive.trimmed
        season.smallest = smallest.trimmed
        season.areas = areas
        season.resting = resting
    }

    func makeSeason() -> Season {
        let season = Season(name: name.trimmed)
        apply(to: season)
        return season
    }
}

/// Everything about a season at once, for changing it later.
struct SeasonFields: View {
    @Binding var draft: SeasonDraft
    var asksWhatRests = true
    /// The commitment is the point, so it comes first and shows what goes with it.
    var isPromise = false

    @State private var showsMore = false

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            if isPromise { promise }
            LineField(label: "What would you call this season?", prompt: "A few words", text: $draft.name)
            LineField(label: "Roughly when might it end?", prompt: "A month, or in your own words", text: $draft.roughEnd)
            HomePicker(areas: $draft.areas)
            VStack(alignment: .leading, spacing: 10) {
                Text("What does it live out?").font(.lfBodyMedium)
                LivesOutPicker(ids: $draft.principleIDs)
            }
            LineField(label: "How do you want to feel?", prompt: "Your declaration, in your own words", text: $draft.lookingOutFor)
            LineField(label: "What would help you to hear on a hard day?", prompt: "Your mindset, one line to carry", text: $draft.mindset)
            LineField(label: "When did you last feel a bit like that?", prompt: "Where you were, or what you were doing", text: $draft.lastFelt)
            if !isPromise {
                DisclosureGroup(isExpanded: $showsMore) {
                    VStack(alignment: .leading, spacing: 22) {
                        promise
                        if asksWhatRests { rests }
                    }
                    .padding(.top, 16)
                } label: {
                    Text(asksWhatRests ? "A commitment, and what can rest" : "A commitment, if you want one").font(.lfBodyMedium)
                }
                .tint(Theme.tealLabel)
            }
        }
        .onAppear { if !draft.commitment.isEmpty || !draft.resting.isEmpty { showsMore = true } }
    }

    @ViewBuilder
    private var promise: some View {
        LineField(label: "What one thing will you commit to?", prompt: "In your own words", text: $draft.commitment)
        LineField(label: "What makes you want this?", prompt: "For the doing of it, for what it brings, or both", text: $draft.motive)
        LineField(label: "What's the smallest version that still counts?", prompt: "For the hard days", text: $draft.smallest)
    }

    private var rests: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Is there a part that can rest for now?").font(.lfBodyMedium)
            AreaPicker(selection: $draft.resting)
            Text("Only until you say. Its page and everything in it stay.")
                .font(.lfCallout)
                .foregroundStyle(.secondary)
        }
    }
}

/// A new season takes a few short steps. One they have opens all at once.
struct SeasonEditor: View {
    let season: Season?

    @Environment(\.modelContext) private var context
    @State private var draft: SeasonDraft

    init(season: Season?) {
        self.season = season
        _draft = State(initialValue: season.map(SeasonDraft.init) ?? SeasonDraft())
    }

    var body: some View {
        if let season {
            EditorSheet(title: "Season", canSave: !draft.isEmpty) {
                draft.apply(to: season)
                SeasonPage.connect(context)
            } content: {
                SeasonFields(draft: $draft)
            }
        } else {
            SeasonSetupView()
        }
    }
}

/// The one line to carry. What it said before stays with the season.
struct MindsetView: View {
    let season: Season

    @Environment(\.modelContext) private var context
    @State private var words: String

    init(season: Season) {
        self.season = season
        _words = State(initialValue: season.mindset)
    }

    var body: some View {
        EditorSheet(title: "Mindset", canSave: words.trimmed != season.mindset) {
            season.say(.mindset, words)
            try? context.save()
        } content: {
            VStack(alignment: .leading, spacing: 20) {
                ForEach(season.principleIDs.compactMap { PrincipleStore.shared.principle(id: $0) }) { principle in
                    Quoted(words: principle.line.isEmpty ? principle.title : principle.line, note: principle.title)
                }
                LineField(label: "What would help you to hear on a hard day?", prompt: "One line, in your own words", text: $words)
                Text("It should still be true on a day you do nothing.").font(.lfCallout).foregroundStyle(.secondary)
            }
        }
    }
}

/// The principles a season lives out. With none to choose from, nothing shows.
struct LivesOut: View {
    let season: Season

    @State private var store = PrincipleStore.shared
    @State private var shown: PrincipleSheet?
    @State private var choosing = false

    private var chosen: [Principle] { season.principleIDs.compactMap { store.principle(id: $0) } }

    var body: some View {
        if !store.all.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("What it lives out").eyebrow()
                if !chosen.isEmpty {
                    CardGroup {
                        ForEach(chosen) { principle in
                            Button { shown = .detail(principle) } label: {
                                HStack(spacing: 14) {
                                    PrincipleIcon(symbol: store.icons[principle.id] ?? SymbolMatcher.fallback)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(principle.title).font(.lfBodyMedium)
                                        if !principle.line.isEmpty { Text(principle.line).font(.lfCallout).foregroundStyle(.secondary).lineSpacing(3) }
                                    }
                                    .multilineTextAlignment(.leading)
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
                Button(chosen.isEmpty ? "Choose a principle or two" : "Change") { choosing = true }
                    .buttonStyle(OutlineButtonStyle(isSmall: true))
            }
            .sheet(item: $shown) { PrincipleSheetView(sheet: $0) }
            .sheet(isPresented: $choosing) { LivesOutView(season: season) }
        }
    }
}

private struct LivesOutView: View {
    let season: Season

    @Environment(\.modelContext) private var context
    @State private var ids: [String]

    init(season: Season) {
        self.season = season
        _ids = State(initialValue: season.principleIDs)
    }

    var body: some View {
        EditorSheet(title: "What it lives out", canSave: ids != season.principleIDs) {
            season.principleIDs = ids
            try? context.save()
        } content: {
            VStack(alignment: .leading, spacing: 20) {
                Text("One or two of your principles. The rest are still yours.").font(.lfCallout).foregroundStyle(.secondary)
                LivesOutPicker(ids: $ids)
            }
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
    @State private var text = Keeping.defaults.string(forKey: SettingsKey.values) ?? ""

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
