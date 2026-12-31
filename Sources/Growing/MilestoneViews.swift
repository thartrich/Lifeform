import SwiftData
import SwiftUI

/// A sun on the horizon: whole for a moment that happened, an outline for one
/// that's still ahead.
struct MilestoneMark: View {
    var areas: [String] = []
    var isAhead = false

    var body: some View {
        Image(systemName: isAhead ? "sun.horizon" : "sun.horizon.fill")
            .font(.lfTitle3)
            .foregroundStyle(areas.first.map { Theme.area($0).label } ?? Theme.tealLabel)
            .frame(width: 30)
            .accessibilityHidden(true)
    }
}

/// One milestone in a list.
struct MilestoneRow: View {
    let note: Note
    /// Left out on its own page, where the area is plain to see.
    var showsArea = true
    /// The season it was ahead for, by name.
    var season = ""

    private var caption: String {
        let date = note.day.formatted(.dateTime.month(.wide).day())
        let names = showsArea ? AreaStore.shared.names(of: note.areas) : ""
        return [date, names, season].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            MilestoneMark(areas: note.areas)
            VStack(alignment: .leading, spacing: 4) {
                Text(caption).font(.lfCaption).foregroundStyle(.secondary)
                Text(note.text).font(.lfBodyMedium).lineSpacing(3).foregroundStyle(Theme.ink)
                if !note.madePossible.isEmpty {
                    Text(note.madePossible).font(.lfCallout).foregroundStyle(.secondary).lineSpacing(3)
                }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("A moment, \(caption). \(note.text)")
    }
}

/// Milestones with a hairline above each. Each opens its own page.
struct MilestoneList: View {
    let notes: [Note]
    var showsArea = true
    /// Off in a sheet, which has nowhere to go.
    var opens = true

    @Query private var seasons: [Season]

    private func season(of note: Note) -> String { seasons.first(where: note.isMilestone(of:))?.title ?? "" }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(notes) { note in
                Rectangle().fill(Theme.line).frame(height: 1)
                if opens {
                    NavigationLink(value: LifeStop.log(.note(note))) { MilestoneRow(note: note, showsArea: showsArea, season: season(of: note)) }
                        .buttonStyle(.plain)
                } else {
                    MilestoneRow(note: note, showsArea: showsArea, season: season(of: note))
                }
            }
        }
    }
}

/// Where a milestone came from and what made it possible. All of it can be
/// left as it is.
struct MilestoneFields: View {
    @Binding var draft: MilestoneDraft
    let pages: [Note]

    private var page: Note? { draft.pageKey.isEmpty ? nil : pages.first { $0.key == draft.pageKey } }

    private func short(_ words: String) -> String { words.count > 60 ? words.prefix(58) + "…" : words }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if !pages.isEmpty {
                HStack(spacing: 12) {
                    Text("It came from").font(.lfBodyMedium)
                    Spacer(minLength: 0)
                    Picker("It came from", selection: $draft.pageKey) {
                        Text("Nothing in particular").tag("")
                        ForEach(pages) { Text(short($0.text)).tag($0.key) }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                }
                .onChange(of: draft.pageKey) { draft.isTheOne = false }
            }
            if let page {
                let wish = page.firstWish
                Quoted(words: wish.words, note: "What you said on \(wish.date.formatted(.dateTime.month(.wide).day()))")
                if !page.lookingOutFor.isEmpty {
                    Toggle("It's the one I was looking out for: “\(short(page.lookingOutFor))”", isOn: $draft.isTheOne)
                        .toggleStyle(.switch)
                        .font(.lfCallout)
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Which part of life is it from? Leave it open if you like.").font(.lfCallout).foregroundStyle(.secondary)
                    AreaPicker(selection: $draft.areas)
                }
            }
            LineField(label: "What made it possible?", prompt: "Only if you want to", text: $draft.made)
        }
    }
}

/// Marks a moment, or changes one that's marked.
struct MarkMilestoneView: View {
    private let note: Note?
    /// The only page on offer, when it began on one.
    private let origin: String?
    /// The season it was ahead for.
    private var season: Season?
    /// Called with one that's marked from a page.
    private var marked: (Note) -> Void = { _ in }

    @Environment(\.modelContext) private var context
    @Query(sort: \Note.createdAt, order: .reverse) private var notes: [Note]
    @State private var draft: MilestoneDraft

    /// From a page. `happened` starts with the moment it was looking out for.
    init(page: Note, happened: Bool = false, marked: @escaping (Note) -> Void = { _ in }) {
        self.marked = marked
        note = nil
        origin = page.key
        _draft = State(initialValue: MilestoneDraft(page: page, happened: happened))
    }

    /// The season's declaration, now that it's true.
    init(season: Season) {
        self.season = season
        note = nil
        origin = nil
        _draft = State(initialValue: MilestoneDraft(season: season))
    }

    /// A note that becomes one, or a milestone to change.
    init(note: Note) {
        self.note = note
        origin = nil
        _draft = State(initialValue: MilestoneDraft(note))
    }

    private var pages: [Note] { notes.filter { $0.isPage && !$0.key.isEmpty } }

    var body: some View {
        EditorSheet(title: season != nil ? "It's true now" : note?.isMilestone == true ? "Moment" : "Mark a moment",
                    saveTitle: note?.isMilestone == true ? "Save" : "Mark it",
                    canSave: !draft.words.trimmed.isEmpty, save: save) {
            VStack(alignment: .leading, spacing: 24) {
                LineField(label: season == nil ? "What happened?" : "What's true now?", prompt: "In your own words", text: $draft.words)
                DatePicker("When was it?", selection: $draft.day, in: ...Date(), displayedComponents: .date)
                    .font(.lfBodyMedium)
                MilestoneFields(draft: $draft, pages: season == nil ? pages.filter { origin == nil || $0.key == origin } : [])
            }
        }
    }

    private func save() {
        let milestone = note ?? Note(draft.words.trimmed, createdAt: draft.day)
        if note == nil { context.insert(milestone) }
        draft.apply(to: milestone, pages: pages)
        if let season {
            milestone.milestoneSeason = season.key
            season.lookingOutFor = ""
        }
        try? context.save()
        Reminders.shared.markHere()
        marked(milestone)
    }
}

/// A milestone on its own: the moment, and where it began.
struct MilestoneView: View {
    let note: Note

    @Environment(\.modelContext) private var context
    @Query private var notes: [Note]
    @Query private var seasons: [Season]
    @State private var editing = false
    @State private var made = ""
    @State private var isShaping = false
    /// The page that what made it possible was given just now.
    @State private var began: Note?
    @State private var showsCare = false

    private var page: Note? { note.milestoneOf.isEmpty ? nil : notes.first { $0.isPage && $0.key == note.milestoneOf } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                HStack(spacing: 10) {
                    MilestoneMark(areas: note.areas)
                    Text(note.day.formatted(date: .complete, time: .omitted)).eyebrow()
                }
                Text(note.text).font(.lfTitle.weight(.bold)).lineSpacing(4).textSelection(.enabled)
                if !note.madePossible.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("What made it possible").eyebrow()
                        Text(note.madePossible).font(.lfBody).lineSpacing(4).textSelection(.enabled)
                    }
                }
                if let page {
                    VStack(alignment: .leading, spacing: 16) {
                        WayHereView(way: WayHere.to(note, from: page), areas: note.areas)
                        NavigationLink(value: LifeStop.log(.note(page))) { Text("See its page") }
                            .buttonStyle(OutlineButtonStyle(isSmall: true))
                    }
                }
                if let season = seasons.first(where: note.isMilestone(of:)) { helped(season) }
                if showsCare { CareCard { showsCare = false } }
                next
                VStack(alignment: .leading, spacing: 12) {
                    Text("Part of").eyebrow()
                    AreaPicker(selection: Binding { note.areas } set: {
                        note.areas = $0
                        try? context.save()
                    })
                }
                WrapLayout(spacing: 10) {
                    Button("Edit") { editing = true }.buttonStyle(OutlineButtonStyle(isSmall: true))
                    Button("Make it just a note") {
                        withAnimation { note.stopBeingMilestone() }
                        try? context.save()
                    }
                    .buttonStyle(OutlineButtonStyle(isSmall: true))
                }
            }
            .column()
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(Paper())
        .navigationTitle("Moment")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .sheet(isPresented: $editing) { MarkMilestoneView(note: note) }
        .sheet(isPresented: $isShaping) { HabitFromMilestoneView(milestone: note) { began($0) } }
    }

    /// The season it was ahead for, and what they said helped.
    private func helped(_ season: Season) -> some View {
        let pages = SeasonHelp.helped(season, in: notes)
        return VStack(alignment: .leading, spacing: 12) {
            Text("From \(season.title)").eyebrow()
            ForEach(pages) { page in
                NavigationLink(value: LifeStop.log(.note(page))) { ThoughtRow(note: page) }.buttonStyle(.plain)
            }
            NavigationLink(value: LifeStop.season(season.isOpen ? nil : season)) { Text("See the season") }
                .buttonStyle(OutlineButtonStyle(isSmall: true))
        }
    }

    // MARK: What's next

    private var growing: Habit? { Habit.growing(in: notes)?.habit }

    @ViewBuilder
    private var next: some View {
        if let began {
            VStack(alignment: .leading, spacing: 12) {
                Text("From here").eyebrow()
                Text("It has its own page now.").font(.lfBody)
                NavigationLink(value: LifeStop.log(.note(began))) { Text("See its page") }
                    .buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        } else if let step = note.nextStep(isFree: growing == nil) {
            switch step {
            case .whatMadeIt:
                NextStepCard(question: step.question, yes: "Keep it", no: "That's enough for now", canGo: !made.trimmed.isEmpty) {
                    note.madePossible = made.trimmed
                    showsCare = Care.isNeeded(for: made)
                    save()
                } pass: {
                    pass()
                } fields: {
                    LineField(label: "In your own words", prompt: "Something you did, or someone who helped", text: $made)
                }
            case .keepGoing:
                NextStepCard(quote: step.quote, question: step.question,
                             detail: growing.map { "One habit grows at a time, and “\($0.words)” is growing now. This can have a page of its own." } ?? "",
                             yes: growing == nil ? "Make it a habit" : "Give it a page", no: "That's enough for now") {
                    if growing == nil { isShaping = true } else { began(note.pageToKeepGoing(in: context)) }
                } pass: {
                    pass()
                }
            case .habit, .room: EmptyView()
            }
        }
    }

    private func began(_ page: Note) {
        note.passNextStep()
        withAnimation { began = page }
        save()
    }

    private func pass() {
        withAnimation { note.passNextStep() }
        save()
    }

    private func save() {
        try? context.save()
        Reminders.shared.markHere()
    }
}

/// The moment a page is looking out for. It has no date and shows no progress,
/// and Lifeform doesn't ask whether they're there yet.
struct LookingOutFor: View {
    let note: Note
    let happened: () -> Void
    let change: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Looking out for").eyebrow()
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    MilestoneMark(areas: note.areas, isAhead: true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(note.lookingOutFor).font(.lfTitle3).lineSpacing(3).textSelection(.enabled)
                        Text("No date. You'll know it when it happens.").font(.lfCallout).foregroundStyle(.secondary)
                    }
                }
                WrapLayout(spacing: 10) {
                    Button("It happened", action: happened).buttonStyle(OutlineButtonStyle(isSmall: true))
                    Button("Change it", action: change).buttonStyle(OutlineButtonStyle(isSmall: true))
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(SoftFill())
        }
    }
}

/// Names a moment ahead, starting from what they first said they'd like.
struct NameAheadView: View {
    let note: Note
    @Environment(\.modelContext) private var context
    @State private var words: String

    init(note: Note) {
        self.note = note
        let wish = note.said.first { $0.ask == .want }?.text ?? ""
        _words = State(initialValue: note.lookingOutFor.isEmpty ? wish : note.lookingOutFor)
    }

    var body: some View {
        // Left empty, the page goes back to looking out for nothing.
        EditorSheet(title: "A moment to look out for", canSave: !words.trimmed.isEmpty || !note.lookingOutFor.isEmpty) {
            note.lookingOutFor = words.trimmed
            try? context.save()
        } content: {
            VStack(alignment: .leading, spacing: 16) {
                LineField(label: "What would tell you you're there?", prompt: "Something you'd see, hear or do", text: $words)
                Text("There's no date and nothing to track. It waits on this page until you say it happened.")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
            }
        }
    }
}

// MARK: - A season

/// A season in their words: what they declared, how it felt, what they marked
/// and what became theirs. No totals, and nothing about what didn't happen.
struct SeasonStoryView: View {
    let season: Season
    let notes: [Note]
    var opens = true

    private var marked: [Note] { SeasonStory.milestones(of: season, in: notes) }
    private var yours: [Habit] { SeasonStory.yours(of: season, in: notes) }

    var body: some View {
        VStack(alignment: .leading, spacing: 32) {
            VStack(alignment: .leading, spacing: 10) {
                Text(season.title).font(.lfDisplay)
                Text(season.span).font(.lfCallout).foregroundStyle(.secondary)
            }
            if !season.lookingOutFor.isEmpty, !season.isOpen {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Declaration").eyebrow()
                    Text(season.lookingOutFor).font(.lfTitle.weight(.bold)).lineSpacing(4).textSelection(.enabled)
                }
            }
            if !season.mindset.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Mindset").eyebrow()
                    Text(season.mindset).font(.lfTitle3).lineSpacing(3).textSelection(.enabled)
                }
            }
            let serves = season.principleIDs.compactMap { PrincipleStore.shared.principle(id: $0)?.title }
            if !serves.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Lived out").eyebrow()
                    Text(serves.joined(separator: ", ")).font(.lfBody).lineSpacing(3)
                }
            }
            if !season.felt.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("How it felt").eyebrow()
                    FeltList(season: season, limit: opens ? 6 : 4, canRemove: opens)
                }
            }
            if !season.commitment.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Commitment").eyebrow()
                    Text(season.commitment).font(.lfTitle3).lineSpacing(3).textSelection(.enabled)
                    if !season.motive.isEmpty { Quoted(words: season.motive, note: "Why I want it") }
                }
            }
            if !marked.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("What you marked").eyebrow()
                    MilestoneList(notes: marked, opens: opens)
                }
            }
            if !yours.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Yours now").eyebrow()
                    ForEach(yours) { Text($0.words).font(.lfBodyMedium).lineSpacing(3) }
                }
            }
        }
    }
}

/// The one time Lifeform asks about a moment named ahead: as a season closes.
struct SeasonCloseView: View {
    let season: Season

    @Environment(\.modelContext) private var context
    @Query(sort: \Note.createdAt, order: .reverse) private var notes: [Note]
    @State private var marking: Note?
    @State private var isHere = false

    private var ahead: [Note] { notes.filter { $0.isUnderway && !$0.lookingOutFor.isEmpty } }

    var body: some View {
        EditorSheet(title: "Close this season", saveTitle: "Close it", canSave: true) {
            SeasonPage.close(season, context)
        } content: {
            VStack(alignment: .leading, spacing: 32) {
                SeasonStoryView(season: season, notes: notes, opens: false)
                if !season.lookingOutFor.isEmpty { milestone }
                LivedLineView(season: season, notes: notes)
                if !ahead.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Did this happen?").eyebrow()
                        ForEach(ahead) { page in
                            HStack(spacing: 12) {
                                MilestoneMark(areas: page.areas, isAhead: true)
                                Text(page.lookingOutFor).font(.lfBodyMedium).lineSpacing(3)
                                Spacer(minLength: 0)
                                Button("It happened") { marking = page }.buttonStyle(OutlineButtonStyle(isSmall: true))
                            }
                            .padding(16)
                            .modifier(SoftFill())
                        }
                        Text("If it's still ahead, leave it. It stays on its page.").font(.lfCallout).foregroundStyle(.secondary)
                    }
                }
                Text("The season stays below, with everything you wrote. You can begin the next one whenever you like.")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
            }
        }
        .sheet(item: $marking) { MarkMilestoneView(page: $0, happened: true) }
        .sheet(isPresented: $isHere) { MarkMilestoneView(season: season) }
    }

    private var milestone: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Is this true now?").eyebrow()
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    MilestoneMark(isAhead: true)
                    Text(season.lookingOutFor).font(.lfTitle3).lineSpacing(3)
                }
                Button("It's true now") { isHere = true }.buttonStyle(OutlineButtonStyle(isSmall: true))
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(SoftFill())
            Text("If not, leave it. You can bring it into your next season, or let it go.")
                .font(.lfCallout)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
        }
    }
}

/// A season that's closed, or one that's resting.
struct PastSeasonView: View {
    let season: Season
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var notes: [Note]
    @Query private var seasons: [Season]
    @State private var isSharing = false

    /// It rests while another is lived, and waits as it was.
    private var waiting: some View {
        let open = seasons.first { $0.isOpen }
        return VStack(alignment: .leading, spacing: 10) {
            Button("Pick it up again") {
                SeasonPage.pickUp(season, context)
                Reminders.shared.markHere()
                dismiss()
            }
            .buttonStyle(.ink)
            Text(open.map { "It's as you left it. “\($0.title)” rests in its place, since you live one season at a time." } ?? "It's as you left it.")
                .font(.lfCallout)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                SeasonStoryView(season: season, notes: notes)
                if season.isResting { waiting }
                if season.endedAt != nil {
                    Button("Share a card…") { isSharing = true }.buttonStyle(OutlineButtonStyle(isSmall: true))
                }
            }
            .column()
        }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .background(Paper())
            .navigationTitle(season.title)
            .sheet(isPresented: $isSharing) { ShareSeasonView(season: season) }
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
    }
}
