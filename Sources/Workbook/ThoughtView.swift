import SwiftData
import SwiftUI

/// The page of something someone keeps going with, called by their own first
/// words: one small step, and everything they've said on the way to it.
struct ThoughtView: View {
    @Bindable var note: Note

    @Environment(\.modelContext) private var context
    @AppStorage(SettingsKey.nextIntention) private var nextIntention = ""
    @Query(sort: \Season.startedAt, order: .reverse) private var seasons: [Season]
    @Query(sort: \WorkbookPage.updatedAt, order: .reverse) private var workbook: [WorkbookPage]
    @State private var isAsking = false
    @State private var isPromising = false
    @State private var isChanging = false
    @State private var opened: ActivityStart?
    @State private var showsCare = false
    @State private var isFinishing = false
    @State private var removing: Said?
    @State private var designing = false
    @Query(sort: \Note.createdAt, order: .reverse) private var notes: [Note]
    @State private var marking: Marking?
    @State private var isNaming = false
    @State private var isShaping = false
    @State private var room = ""
    /// Marked just now, to open once the sheet has closed.
    @State private var marked: Note?
    @State private var showsMore = false
    @State private var looking: NearbyStart?

    private enum Marking: String, Identifiable {
        case new, happened
        var id: Self { self }
    }

    private var milestones: [Note] { notes.filter { $0.isMilestone && !note.key.isEmpty && $0.milestoneOf == note.key } }
    /// The habit growing on another page.
    private var other: Note? { Habit.growing(in: notes).flatMap { $0.key == note.key ? nil : $0 } }

    /// The one next step this page can offer now.
    private var offer: NextStep? { showsCare ? nil : note.nextStep(isFree: other == nil) }
    private func isHabit(_ offer: NextStep?) -> Bool {
        if case .habit = offer { return true }
        return false
    }

    private var season: Season? { seasons.first { $0.endedAt == nil } }
    /// The open season, when this is its commitment.
    private var promise: Season? { season.flatMap { !note.key.isEmpty && $0.pageKey == note.key ? $0 : nil } }
    private var worked: [WorkbookPage] { workbook.filter { !note.key.isEmpty && $0.noteKey == note.key && $0.keptAt != nil } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        AreaDots(areas: note.areas)
                        Text(note.standing).font(.lfCallout).foregroundStyle(.secondary)
                    }
                    Text(note.text).font(.lfTitle.weight(.bold)).lineSpacing(4).textSelection(.enabled)
                }
                if showsCare { CareCard { showsCare = false } }
                if isAsking {
                    QuestionCard(note: note) { needsCare in
                        isAsking = false
                        showsCare = needsCare
                    }
                } else {
                    // One thing at a time: it takes the step's place until it's answered.
                    if let offer { nextStep(offer) }
                    if let habit = note.habit { GrowingHabit(note: note, habit: habit, other: other) { isShaping = true } }
                    if note.isUnderway, !isHabit(offer) { step }
                    if note.isUnderway, let plan = note.plan, plan.isAhead() {
                        PlanCard(plan: plan) { looking = .change(plan) } letGo: { letGo() }
                    }
                }
                if !note.lookingOutFor.isEmpty {
                    LookingOutFor(note: note) { marking = .happened } change: { isNaming = true }
                }
                if let season, SeasonHelp.canHelp(note, season) { HelpsSwitch(season: season, helper: note) }
                if !note.yours.isEmpty { YoursNow(notes: [note]) }
                if let promise { commitment(promise) }
                // Near the top until there's one, so it isn't missed.
                if note.areas.isEmpty, !note.isFromSeason { about }
                if !worked.isEmpty { pages }
                if !moments.isEmpty { story }
                // A commitment's areas are chosen with its season.
                if !note.isFromSeason, !note.areas.isEmpty { about }
                next
            }
            .column()
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(Paper())
        .navigationTitle(note.areas.first.map { AreaStore.shared.name(of: $0) } ?? "Under way")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .sheet(isPresented: $isPromising) { PromiseView(note: note, season: season) }
        .sheet(isPresented: $isChanging) { if let promise { FormChangeView(season: promise) } }
        .sheet(item: $opened) { ActivityView(start: $0) }
        .sheet(item: $marking, onDismiss: {
            if let marked { AppState.shared.openMilestone(marked, from: note) }
            marked = nil
        }) { MarkMilestoneView(page: note, happened: $0 == .happened) { marked = $0 } }
        .sheet(isPresented: $isNaming) { NameAheadView(note: note) }
        .sheet(item: $looking) { NearbyView(note: note, start: $0) }
        .sheet(isPresented: $isShaping) { HabitEditView(note: note) }
        .sheet(isPresented: $isFinishing) { FinishView(note: note) }
        .modifier(DesignTogether(isPresented: $designing, areas: note.areas, offered: note.text))
        .confirmationDialog("Remove this answer?", isPresented: isRemoving, titleVisibility: .visible, presenting: removing) { answer in
            Button("Remove", role: .destructive) { remove(answer) }
        } message: { _ in
            Text("The rest of the page stays.")
        }
    }

    // MARK: What's next

    @ViewBuilder
    private func nextStep(_ step: NextStep) -> some View {
        switch step {
        case .habit:
            NextStepCard(eyebrow: "Next small step", quote: step.quote, question: step.question, detail: "You tried “\(note.step)”",
                         yes: "Make it a habit", no: "Not now") {
                isShaping = true
            } pass: {
                pass()
            }
        case .room(let habit):
            NextStepCard(question: step.question, detail: "“\(habit)” just happens now. If there's a moment it could lead to, name it here.",
                         yes: "Look out for it", no: "That's enough for now", canGo: !room.trimmed.isEmpty) {
                let words = room.trimmed
                withAnimation {
                    note.lookingOutFor = words
                    note.passNextStep()
                    showsCare = Care.isNeeded(for: words)
                }
                room = ""
                try? context.save()
                Reminders.shared.markHere()
            } pass: {
                pass()
            } fields: {
                LineField(label: "In your own words", prompt: "Something you'd see, hear or do", text: $room)
            }
        case .whatMadeIt, .keepGoing: EmptyView()
        }
    }

    private func pass() {
        withAnimation { note.passNextStep() }
        try? context.save()
    }

    // MARK: The step

    private var step: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Next small step").eyebrow()
            VStack(alignment: .leading, spacing: 14) {
                Text(note.step.isEmpty ? "Not yet, and that's fine" : note.step)
                    .font(.lfTitle3)
                    .lineSpacing(3)
                    .foregroundStyle(note.step.isEmpty ? .secondary : .primary)
                    .textSelection(.enabled)
                Text(waiting).font(.lfCallout).foregroundStyle(.secondary)
                WrapLayout(spacing: 10) {
                    Button(note.said.isEmpty ? "See the first question" : "Pick it up") { isAsking = true }
                        .buttonStyle(InkButtonStyle(isSmall: true))
                    if !note.step.isEmpty {
                        if nextIntention == note.step {
                            Label("Waiting for your next practice", systemImage: "checkmark")
                                .font(.lfCallout)
                                .foregroundStyle(.secondary)
                                .padding(.vertical, 8)
                        } else {
                            Button("Carry it to my next practice") { nextIntention = note.step }
                                .buttonStyle(OutlineButtonStyle(isSmall: true))
                        }
                    }
                }
                if !showsCare, let outing = note.outing { nearby(outing) }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(SoftFill())
        }
    }

    /// One line, for a step that's about going somewhere.
    private func nearby(_ outing: Outing) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Rectangle().fill(Theme.line).frame(height: 1)
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                Button("Lifeform can look for a few places") { looking = .look(outing) }
                    .foregroundStyle(Theme.tealLabel)
                Spacer(minLength: 0)
                Button("Not now") {
                    withAnimation { note.nearbyPassed = note.step }
                    try? context.save()
                }
                .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .font(.lfCallout)
        }
    }

    /// The step stays, and asks again in a week.
    private func letGo() {
        withAnimation {
            note.plan = nil
            note.askAt = AskAgain.week.date()
        }
        try? context.save()
        Task { await Reminders.shared.reschedule() }
    }

    private var waiting: String {
        guard let day = note.askAt, note.passes < 3 else { return "The next question waits here." }
        if day <= Date() { return "Today has it, or pick it up here." }
        return "Asks again " + day.formatted(.dateTime.weekday(.wide).month(.wide).day())
    }

    // MARK: What they've said

    private var story: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What you've said").eyebrow()
            VStack(alignment: .leading, spacing: 0) {
                ForEach(moments) { moment in
                    if let milestone = moment.milestone {
                        NavigationLink(value: LifeStop.log(.note(milestone))) { MilestoneRow(note: milestone, showsArea: false) }
                            .buttonStyle(.plain)
                    } else {
                        line(moment.date, moment.title, moment.words)
                            .contextMenu {
                                if let answer = moment.answer {
                                    Button("Remove…", systemImage: "trash", role: .destructive) { removing = answer }
                                }
                            }
                    }
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
                line(note.createdAt, "Your first words", note.text)
            }
        }
    }

    private struct Moment: Identifiable {
        let id: String
        let date: Date
        let title: String
        let words: String
        var answer: Said?
        var milestone: Note?
    }

    /// Answers, and the forms the commitment has taken since it was this page.
    private var moments: [Moment] {
        let answers = note.said.map { Moment(id: $0.id.uuidString, date: $0.date, title: $0.asked, words: $0.text, answer: $0) }
        let promised = seasons.filter { !note.key.isEmpty && $0.pageKey == note.key }
        let changes = promised.flatMap { season in
            season.changes.filter { $0.date > (season.pageFrom ?? season.startedAt) }.map { change in
                Moment(id: "form \(change.date.timeIntervalSince1970)", date: change.date, title: "The commitment's new form", words: change.to)
            }
        }
        let marked = milestones.enumerated().map { index, note in
            Moment(id: "milestone \(index)", date: note.day, title: "Milestone", words: note.text, milestone: note)
        }
        return (answers + changes + marked).sorted { $0.date > $1.date }
    }

    // MARK: The commitment and the workbook

    private func commitment(_ season: Season) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("This season's commitment").eyebrow()
            Text(season.commitment).font(.lfTitle3).lineSpacing(3).textSelection(.enabled)
            if !season.motive.isEmpty { Quoted(words: season.motive, note: "Why I want it") }
            if !season.smallest.isEmpty { Quoted(words: season.smallest, note: "Still counts") }
            WrapLayout(spacing: 10) {
                Button("Change its form") { isChanging = true }.buttonStyle(OutlineButtonStyle(isSmall: true))
                Button("See the season") { AppState.shared.openSeason() }.buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        }
    }

    private var pages: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("From your activities").eyebrow()
            ForEach(worked) { page in
                NavigationLink(value: LifeStop.page(page)) { PageCard(page: page) }.buttonStyle(.plain)
            }
        }
    }

    /// What fits its part of life first, then the rest by what they're for.
    private var activityMenu: some View {
        let close = Activity.offered.filter { activity in
            guard let area = activity.area else { return false }
            return note.areas.contains(area)
        }
        let others = Activity.offered.filter { !close.contains($0) }
        return Menu {
            if !close.isEmpty {
                Section("Made for \(AreaStore.shared.names(of: note.areas))") { ForEach(close) { choice($0) } }
            }
            ForEach(Activity.Need.allCases) { need in
                let found = others.filter { $0.need == need }
                if !found.isEmpty { Section(need.rawValue) { ForEach(found) { choice($0) } } }
            }
        } label: {
            rowLabel("Work on it in an activity", "Its small step comes back here", symbol: "chevron.up.chevron.down")
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
    }

    private func choice(_ activity: Activity) -> some View {
        Button(activity.title, systemImage: activity.symbol) {
            opened = ActivityStart(activity: activity, firstCard: note.step.isEmpty ? note.text : note.step, note: note)
        }
    }

    private func line(_ date: Date, _ question: String, _ words: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("\(date.formatted(.dateTime.month(.abbreviated).day())) · \(question)")
                .font(.lfCaption)
                .foregroundStyle(.secondary)
            Text(words).font(.lfBody).lineSpacing(4).textSelection(.enabled)
        }
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var isRemoving: Binding<Bool> {
        Binding { removing != nil } set: { if !$0 { removing = nil } }
    }

    private func remove(_ answer: Said) {
        note.said.removeAll { $0.id == answer.id }
        // What comes next follows from what's left.
        note.pickedQuestion = ""
        note.pickedQuote = ""
        // The step goes with its answer, back to the one before it.
        if answer.ask.isStep, note.step == answer.text {
            note.step = note.said.last { $0.ask.isStep }?.text ?? ""
            if note.step.isEmpty { note.askAt = nil }
            note.plan = nil
        }
        try? context.save()
    }

    // MARK: Its area, and where it could go

    private var about: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Part of").eyebrow()
            AreaPicker(selection: Binding { note.areas } set: {
                note.areas = $0
                try? context.save()
            })
        }
    }

    /// Folded while there's a step to take, so the page has one next thing.
    @ViewBuilder
    private var next: some View {
        if note.isUnderway {
            DisclosureGroup(isExpanded: $showsMore) {
                choices.padding(.top, 14)
            } label: {
                Text("More you can do here").font(.lfBodyMedium).foregroundStyle(Theme.ink)
            }
            .tint(Theme.tealLabel)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                Text("Where it could go").eyebrow()
                choices
            }
        }
    }

    private var choices: some View {
        Group {
            CardGroup {
                row("Mark a milestone", "A moment worth marking, in your own words") { marking = .new }
                if note.isUnderway {
                    if note.lookingOutFor.isEmpty {
                        row("Name a moment to look out for", "Something to work towards, with no date") { isNaming = true }
                    }
                    if note.canBecomeHabit {
                        if let other, let habit = other.habit {
                            row("Make a habit of it", "One grows at a time, and “\(habit.words)” is growing now") { AppState.shared.openPage(other) }
                        } else {
                            row("Make a habit of it", "Something tiny, after a moment your day already has") { isShaping = true }
                        }
                    }
                    activityMenu
                    if promise == nil {
                        row("Make it this season's commitment", "Filled in from what you've said") { isPromising = true }
                    }
                    if Together.shared.isAvailable {
                        row("Design it with someone", "A new page. Nothing you've said here comes along") { designing = true }
                    }
                    row("Let it rest", "It stays here, and Today won't bring it up") {
                        note.restingSince = Date()
                        note.pauseHabit()
                        isAsking = false
                    }
                    row("Finish it", "Say what you want to remember, if you like") { isFinishing = true }
                } else {
                    row("Pick it up again", "Back under way, with everything you've said") { note.keepGoing() }
                }
                if note.said.isEmpty, promise == nil, !note.isFromSeason {
                    row("Keep it as just a note", "In Look back, with no questions") { note.stopBeingPage() }
                }
            }
        }
    }

    private func row(_ title: String, _ detail: String, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation { action() }
            try? context.save()
            Task { await Reminders.shared.reschedule() }
        } label: {
            rowLabel(title, detail)
        }
        .buttonStyle(.plain)
    }

    private func rowLabel(_ title: String, _ detail: String, symbol: String = "chevron.right") -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.lfBodyMedium)
                Text(detail).font(.lfCallout).foregroundStyle(.secondary).multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            Image(systemName: symbol).font(.lfCaption).foregroundStyle(.secondary)
        }
        .foregroundStyle(Theme.ink)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

/// The last question, which can be left empty.
private struct FinishView: View {
    let note: Note
    @Environment(\.modelContext) private var context
    @State private var words = ""

    var body: some View {
        EditorSheet(title: "Finish it", canSave: true) {
            if !words.trimmed.isEmpty {
                note.answer(words.trimmed, to: .remember, question: Ask.remember.questions[0], again: .never)
            }
            note.askAt = nil
            note.finishedAt = Date()
            note.pauseHabit()
            try? context.save()
            Task { await Reminders.shared.reschedule() }
        } content: {
            VStack(alignment: .leading, spacing: 24) {
                Text(note.text).font(.lfTitle3).lineSpacing(3)
                LineField(label: Ask.remember.questions[0], prompt: "Optional", text: $words)
            }
        }
    }
}

/// A page in a list: its first words and its step.
struct ThoughtRow: View {
    let note: Note

    private var next: String {
        if note.isGrowing, let habit = note.habit { return "Growing: \(habit.words)" }
        return note.step.isEmpty ? "The next question waits here" : "Next: \(note.step)"
    }

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text(note.text).font(.lfTitle3).lineSpacing(3).lineLimit(3)
                Text(note.isResting ? note.standing : next)
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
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
}
