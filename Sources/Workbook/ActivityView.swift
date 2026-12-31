import SwiftData
import SwiftUI

/// What the activity screen opens with: a new page or one already begun.
struct ActivityStart: Identifiable {
    let activity: Activity
    var page: WorkbookPage?
    /// Words brought from Today, already on the board.
    var firstCard = ""
    /// The page it was opened from. Its small step goes back there.
    var note: Note?
    /// The season it was opened from. Its page helps with it.
    var season: Season?
    /// Called once those words are on a saved page.
    var taken: () -> Void = {}

    var id: String { activity.id + (page.map { "\($0.startedAt.timeIntervalSince1970)" } ?? "") }
}

/// One activity: what it's for, the board, a question or two, and one small
/// thing to try. Everything is saved as it's made, so it can be left at any
/// point and picked up another day.
struct ActivityView: View {
    let activity: Activity
    private let firstCard: String
    private let taken: () -> Void
    private let from: Note?
    private let helping: Season?

    private enum Stage: Hashable {
        case start
        case board
        case step(Int)
        /// A question on a page from before the boards.
        case written(Int)
        case smallTry
        /// The area's line on My designed life.
        case line
        case close
        /// The page is kept, and what could follow from it.
        case kept
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @AppStorage(SettingsKey.nextIntention) private var nextIntention = ""
    @Query(sort: \Entry.date, order: .reverse) private var entries: [Entry]
    @Query(sort: \Season.startedAt, order: .reverse) private var seasons: [Season]
    @Query(sort: \WorkbookPage.updatedAt, order: .reverse) private var pages: [WorkbookPage]
    @Query private var notes: [Note]

    /// nil until there's something to keep.
    @State private var page: WorkbookPage?
    @State private var items: [PageItem] = []
    @State private var answers: [PageAnswer] = []
    @State private var blankItems: [PageItem] = []
    @State private var blankAnswers: [PageAnswer] = []
    @State private var smallTry = ""
    @State private var again: AskAgain = .week
    @State private var lifeLine = ""
    @State private var selected: String?
    @State private var isHolding = false
    @State private var stage: Stage
    @State private var isReady = false
    /// The small thing as it was when the page was last kept.
    @State private var keptTry = ""
    /// The page the small thing was given.
    @State private var began: Note?
    @State private var dictation = Dictation()
    /// Lines they wrote before that could start this one. nil until it has looked.
    @State private var broughtBack: [OwnWords.Line]?

    private var areaName: String { activity.area.map { AreaStore.shared.name(of: $0) } ?? "" }

    /// Pages made before the boards hold only writing, and keep opening as they were.
    private let isWritten: Bool
    private let beginsNew: Bool

    init(start: ActivityStart) {
        activity = start.activity
        firstCard = start.firstCard
        taken = start.taken
        from = start.note
        helping = start.season
        isWritten = start.page.map { !$0.hasBoard } ?? false
        beginsNew = start.page == nil
        _page = State(initialValue: start.page)
        _stage = State(initialValue: start.page == nil ? .start : .board)
    }

    private var season: Season? { seasons.first { $0.endedAt == nil } }
    /// Where its small step goes, for one that began on a page.
    private var home: Note? {
        if let from { return from }
        guard let key = page?.noteKey, !key.isEmpty else { return nil }
        return notes.first { $0.isPage && $0.key == key }
    }

    /// The page before this one, to look at beside it.
    private var lastTime: WorkbookPage? {
        pages.first { $0.activityRaw == activity.id && $0.keptAt != nil && $0.persistentModelID != page?.persistentModelID }
    }

    private var stages: [Stage] {
        var all: [Stage] = beginsNew ? [.start] : []
        if isWritten {
            all += answers.indices.map { Stage.written($0) }
        } else {
            all.append(.board)
            all += activity.steps.indices.map { Stage.step($0) }
        }
        all.append(.smallTry)
        if activity.area != nil && !isWritten { all.append(.line) }
        if !smallTry.trimmed.isEmpty { all.append(.close) }
        return all
    }

    var body: some View {
        ZStack {
            Paper()
            ScrollView {
                content
                    .frame(maxWidth: 560, alignment: .leading)
                    .padding(24)
                    .frame(maxWidth: .infinity)
            }
            .id(stage)
            .scrollDisabled(isHolding)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaBar(edge: .top) { topBar }
            .safeAreaBar(edge: .bottom) { bottomBar }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .scrollEdgeEffectStyle(.soft, for: .bottom)
        }
        .tint(Theme.tealLabel)
        .animation(.easeInOut(duration: 0.35), value: stage)
        .onAppear(perform: open)
        .task(id: stage) { await bringBack() }
        .onChange(of: items) { write() }
        .onChange(of: answers) { write() }
        .onChange(of: smallTry) { write() }
        .onChange(of: isHolding) { write() }
        .onDisappear {
            dictation.release()
            isHolding = false
            write()
            keepLine()
            try? context.save()
        }
        #if os(macOS)
        .frame(minWidth: 600, idealWidth: 640, minHeight: 560, idealHeight: 760)
        #endif
    }

    // MARK: Stages

    @ViewBuilder
    private var content: some View {
        switch stage {
        case .start: ActivityIntro(activity: activity)
        case .board: board
        case .step(let index):
            if activity.steps.indices.contains(index) { step(activity.steps[index]) }
        case .written(let index):
            if answers.indices.contains(index) { written(answers[index]) }
        case .smallTry:
            VStack(alignment: .leading, spacing: 20) {
                heading("One small thing", activity.smallTryQuestion)
                if let chosen {
                    said(chosen.text, note: "You chose")
                } else if !isWritten, let reading = activity.board.reading(items) {
                    said(reading.words, note: reading.note)
                }
                AnswerField(text: $smallTry, dictation: dictation)
                if let home, home.step != smallTry.trimmed {
                    Text("It becomes the next small step for “\(home.text)”")
                        .font(.lfCallout)
                        .foregroundStyle(.secondary)
                        .lineSpacing(3)
                    AskAgainPicker(selection: $again)
                }
            }
        case .line:
            VStack(alignment: .leading, spacing: 20) {
                heading(areaName, "What do you want this part of your life to be?", area: activity.area)
                Text("One line, in your own words. It goes on \(LifeView.title), and you can change it any time.")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
                if let chosen { said(chosen.text, note: "You chose") }
                AnswerField(text: $lifeLine, dictation: dictation)
            }
        case .kept: kept
        case .close:
            VStack(alignment: .leading, spacing: 20) {
                heading("Something to try", "“\(smallTry.trimmed)”")
                Text("Carry it as your next intention, or just keep the page.")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
            }
        }
    }

    /// The page is safe before anything is offered.
    private var kept: some View {
        VStack(alignment: .leading, spacing: 24) {
            heading(activity.title, "You kept the page.")
            said(smallTry, note: "One small thing")
            if let began {
                VStack(alignment: .leading, spacing: 12) {
                    Text("It has its own page now. In a week, it asks how it went.").font(.lfBody).lineSpacing(3)
                    Button("See its page") {
                        dismiss()
                        AppState.shared.openPage(began)
                    }
                    .buttonStyle(OutlineButtonStyle(isSmall: true))
                }
            } else {
                NextStepCard(question: NextStep.activityQuestion, detail: "It gets a page of its own, and asks how it went in a week.",
                             yes: "Keep going", no: "Just keep the page") {
                    guard let page else { return dismiss() }
                    withAnimation { began = page.keepGoing(in: context) }
                    Reminders.shared.markHere()
                } pass: {
                    dismiss()
                }
            }
        }
    }

    private var board: some View {
        VStack(alignment: .leading, spacing: 20) {
            heading(activity.board.move, activity.boardQuestion)
            if let lead = activity.lead, let index = answers.firstIndex(where: { $0.id == lead.id }) {
                LineField(label: lead.label, prompt: lead.question, text: $answers[index].text)
            }
            CardAdder(prompt: activity.cardPrompts[items.count % max(activity.cardPrompts.count, 1)], dictation: dictation) { add($0) }
            BoardView(board: activity.board, items: $items, selected: $selected, isHolding: $isHolding)
            if let index = items.firstIndex(where: { $0.id == selected }) {
                CardEditor(item: $items[index], board: activity.board, color: CardColors(items).label(of: items[index])) {
                    items.removeAll { $0.id == selected }
                    selected = nil
                }
            } else if !items.isEmpty {
                hint
            }
            if let reading = activity.board.reading(items) { said(reading.words, note: reading.note) }
            starters
            if let lastTime { LastTime(page: lastTime) }
        }
    }

    /// On some boards a tap already does something, so cards are changed from here.
    private var hint: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(activity.board.hint).font(.lfCaption).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if activity.board.tapActs {
                Menu("Change a card") {
                    ForEach(items) { item in
                        Button(item.text) { selected = item.id }
                    }
                }
                .menuStyle(.button)
                .buttonStyle(.borderless)
                .fixedSize()
            }
        }
    }

    private func step(_ step: ActivityStep) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            heading(step.label, step.choosing ?? step.writing ?? "")
            if step.choosing == nil, let reading = activity.board.reading(items) { said(reading.words, note: reading.note) }
            if step.choosing != nil {
                let choices = activity.choices(for: step, items: items)
                if choices.isEmpty {
                    Text("Your cards will be here once you've made some.").font(.lfBody).foregroundStyle(.secondary)
                }
                VStack(spacing: 8) {
                    ForEach(Array(choices.enumerated()), id: \.offset) { _, words in
                        PickRow(words: words, isOn: text(of: step.choiceID).wrappedValue == words) { choose(words, in: step) }
                    }
                }
            }
            if let writing = step.writing {
                if step.choosing != nil { Text(writing).font(.lfTitle3).lineSpacing(3).padding(.top, 8) }
                AnswerField(text: text(of: step.id), dictation: dictation)
                if let before = lastTime?.answers.first(where: { $0.id == step.id }) { saidBefore(before.text) }
            }
            if step.id == "milestone" { milestone(text(of: step.id).wrappedValue) }
            if step.id == "hard day" { motive(text(of: step.choiceID).wrappedValue) }
        }
    }

    /// The chosen reason can become the one their season shows. Only if they say so.
    @ViewBuilder
    private func motive(_ reason: String) -> some View {
        if let season, !reason.trimmed.isEmpty {
            if season.motive == reason {
                Text("This is the reason your season shows.").font(.lfCallout).foregroundStyle(.secondary)
            } else {
                said(season.motive, note: "Your season shows this now")
                Button(season.motive.trimmed.isEmpty ? "Show it with my season" : "Show my choice instead") {
                    season.motive = reason
                    try? context.save()
                }
                .buttonStyle(.outline)
            }
        }
    }

    /// Their words can become what the season is heading for. Only if they say so.
    @ViewBuilder
    private func milestone(_ words: String) -> some View {
        if let season, !words.trimmed.isEmpty {
            if season.lookingOutFor == words.trimmed {
                Text("This is your season's declaration.").font(.lfCallout).foregroundStyle(.secondary)
            } else {
                said(season.lookingOutFor, note: "Your season's declaration now")
                Button(season.lookingOutFor.trimmed.isEmpty ? "Make it my season's declaration" : "Use these words instead") {
                    season.say(.declaration, words)
                    try? context.save()
                }
                .buttonStyle(.outline)
            }
        }
    }

    private func written(_ answer: PageAnswer) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            heading(answer.label, answer.question)
            AnswerField(text: text(of: answer.id), dictation: dictation)
        }
    }

    // MARK: Pieces

    private func heading(_ eyebrow: String, _ title: String, area: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                if let area { AreaDot(area: area) }
                Text(eyebrow).eyebrow()
            }
            Text(title).font(.lfTitle).lineSpacing(4)
        }
    }

    /// The person's own words from earlier.
    @ViewBuilder
    private func said(_ words: String, note: String) -> some View {
        if !words.trimmed.isEmpty { Quoted(words: words.trimmed, note: note) }
    }

    @ViewBuilder
    private func saidBefore(_ words: String) -> some View {
        if let lastTime { said(words, note: "Last time, " + lastTime.startedAt.formatted(.dateTime.month(.wide).day())) }
    }

    /// What they picked, to read above the last questions.
    private var chosen: PageAnswer? { answers.first { $0.isChoice && !$0.text.trimmed.isEmpty } }

    private func text(of id: String) -> Binding<String> {
        Binding {
            answers.first { $0.id == id }?.text ?? ""
        } set: { new in
            if let index = answers.firstIndex(where: { $0.id == id }) { answers[index].text = new }
        }
    }

    private func choose(_ words: String, in step: ActivityStep) {
        let choice = text(of: step.choiceID)
        choice.wrappedValue = choice.wrappedValue == words ? "" : words
    }

    // MARK: Cards from their own words

    /// Things they've already said, to put on the board with a tap.
    @ViewBuilder
    private var starters: some View {
        switch activity.starter {
        case .evenings:
            let notes = eveningNotes
            if !notes.isEmpty {
                offer("From your evenings") {
                    ForEach(notes) { note in
                        StarterRow(words: note.item.text, when: note.date.formatted(.dateTime.weekday(.wide).month(.wide).day())) {
                            withAnimation { items.append(note.item) }
                        }
                    }
                }
            }
        case .motive:
            if let words = season?.motive.trimmed, !words.isEmpty, !isOnBoard(words) {
                offer("When you made the commitment") { StarterRow(words: words, when: nil) { add(words) } }
            }
        case .none, .areas:
            EmptyView()
        }
        let lines = Assist.shared.isOn ? (broughtBack ?? []).filter { !isOnBoard($0.words) } : []
        if !lines.isEmpty {
            offer("A few things you wrote") {
                ForEach(lines) { line in
                    StarterRow(words: line.words, when: line.date.formatted(.dateTime.month(.wide).day())) { add(line.words) }
                }
            }
        }
        if let again = cardsAgain {
            Button("Bring back last time's cards") { withAnimation { again.forEach { add($0) } } }
                .buttonStyle(.outline)
        }
    }

    private func offer<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).eyebrow()
            content()
        }
        .padding(.top, 8)
    }

    private struct EveningNote: Identifiable {
        let id: String
        let date: Date
        let item: PageItem
    }

    /// Recent evening notes that aren't on the board yet. They begin on the
    /// side the person already gave them.
    private var eveningNotes: [EveningNote] {
        var notes: [EveningNote] = []
        for entry in entries.prefix(14) {
            for (words, x) in [(entry.gave.trimmed, 0.78), (entry.drained.trimmed, 0.22)] where !words.isEmpty {
                guard !isOnBoard(words), !notes.contains(where: { $0.item.text == words }) else { continue }
                var item = activity.board.newItem(words, count: items.count)
                item.x = x
                item.isPlaced = true
                notes.append(EveningNote(id: words, date: entry.date, item: item))
            }
        }
        return Array(notes.prefix(6))
    }

    /// Last time's cards, while this board is still empty.
    private var cardsAgain: [String]? {
        guard items.isEmpty, activity.starter != .evenings, let lastTime, !lastTime.items.isEmpty else { return nil }
        return lastTime.items.map(\.text)
    }

    /// Looks once, while the board is open. Nothing shows until it has found
    /// something, so the board never waits for it.
    private func bringBack() async {
        guard stage == .board, !isWritten, broughtBack == nil, page?.keptAt == nil,
              let looksFor = OwnWords.looksFor[activity.id], Placer.unavailableReason == nil else { return }
        let lines = OwnWords.lines(from: OwnWords.sources(entries, notes), area: activity.area ?? season?.areas.first)
        guard let found = await Placer.ownWords(for: looksFor, from: lines), !Task.isCancelled else { return }
        withAnimation { broughtBack = found }
    }

    private func isOnBoard(_ words: String) -> Bool { items.contains { $0.text == words } }

    private func add(_ words: String) {
        let item = activity.board.newItem(words, count: items.count)
        if case .sizes = activity.board {
            items.append(Board.makeRoom(for: item, in: items))
        } else {
            items.append(item)
        }
    }

    // MARK: Bars

    /// The menu goes to any part, in any order.
    private var topBar: some View {
        HStack {
            Button("Close", systemImage: "xmark") { dismiss() }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .keyboardShortcut(.cancelAction)
            Spacer()
            Menu {
                ForEach(stages.filter { $0 != .close }, id: \.self) { stage in
                    Button(name(of: stage)) { go(to: stage) }
                }
            } label: {
                Text(activity.title).font(.lfBodyMedium)
            }
            .menuStyle(.button)
            .buttonStyle(.borderless)
            .fixedSize()
            .disabled(stage == .kept)
            Spacer()
            Color.clear.frame(width: 24, height: 24)
        }
        .padding()
    }

    private func name(of stage: Stage) -> String {
        switch stage {
        case .start: "About this"
        case .board: activity.board.move
        case .step(let index): activity.steps[index].label
        case .written(let index): answers[index].label
        case .smallTry: "One small thing"
        case .line: "Your line for \(areaName.lowercased())"
        case .close: "Something to try"
        case .kept: "You kept the page"
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 14) {
            if stage != stages.first, stage != .kept {
                Button("Back") { step(by: -1) }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.tealLabel)
            }
            Spacer()
            if stage == .kept {
                // Until they've chosen, the two choices are on the page.
                if began != nil { Button("Done") { dismiss() }.buttonStyle(.ink) }
            } else if stage == .close {
                Button("Keep the page") { keep(carrying: false) }.buttonStyle(.outline)
                Button("Carry it") { keep(carrying: true) }.buttonStyle(.ink)
            } else if stage == stages.last {
                Button("Keep the page") { keep(carrying: false) }.buttonStyle(.ink)
            } else {
                Button(stage == .start ? "Begin" : "Next") { step(by: 1) }.buttonStyle(.ink)
            }
        }
        .padding()
    }

    private func step(by count: Int) {
        let all = stages
        guard let now = all.firstIndex(of: stage), all.indices.contains(now + count) else { return }
        go(to: all[now + count])
    }

    private func go(to next: Stage) {
        dictation.release()
        selected = nil
        dropOldChoices()
        keepLine()
        try? context.save()
        stage = next
    }

    /// A choice goes when its card has been changed or taken away.
    private func dropOldChoices() {
        guard !isWritten else { return }
        for step in activity.steps {
            guard let index = answers.firstIndex(where: { $0.id == step.choiceID }), !answers[index].text.isEmpty else { continue }
            if !activity.choices(for: step, items: items).contains(answers[index].text) { answers[index].text = "" }
        }
    }

    // MARK: Keeping

    private func open() {
        guard !isReady else { return }
        blankItems = activity.blankItems(areas: AreaStore.shared.all, name: AreaStore.shared.name(of:))
        if activity.id == Activity.whereIStand.id { blankItems = LifePlaces.shared.placing(blankItems) }
        blankAnswers = activity.blankAnswers(commitment: season?.commitment ?? "")
        if let page {
            items = page.items
            // One still being worked on picks up where the wheel is now. A
            // kept page stays as it was that day.
            if activity.id == Activity.whereIStand.id, page.keptAt == nil { items = LifePlaces.shared.placing(items) }
            answers = page.answers
            smallTry = page.smallTry
            if page.keptAt != nil { keptTry = page.smallTry.trimmed }
            if isWritten { stage = openingQuestion(of: page) }
        } else {
            items = blankItems
            answers = blankAnswers
        }
        if let area = activity.area { lifeLine = LifeLines.shared.line(for: area) }
        isReady = true
        if page == nil, from != nil, !firstCard.trimmed.isEmpty {
            // It's still on its page, so nothing is begun until they do something here.
            add(firstCard.trimmed)
            blankItems = items
        } else if page == nil, !firstCard.trimmed.isEmpty {
            add(firstCard.trimmed)
            write()
            try? context.save()
            taken()
        }
    }

    /// Back to where they left off.
    private func openingQuestion(of page: WorkbookPage) -> Stage {
        guard !page.answers.isEmpty else { return .smallTry }
        guard page.keptAt == nil else { return .written(0) }
        return page.answers.firstIndex { $0.text.trimmed.isEmpty }.map { Stage.written($0) } ?? .smallTry
    }

    /// Saves as they go, once a card is let go of. Nothing is kept until
    /// there's something on the page.
    private func write() {
        guard isReady, !isHolding else { return }
        if movesWheel { LifePlaces.shared.follow(items, from: page?.items ?? blankItems) }
        if page == nil {
            guard items != blankItems || answers != blankAnswers || !smallTry.trimmed.isEmpty else { return }
            let new = WorkbookPage(activity: activity)
            new.noteKey = from?.key ?? ""
            if let helping { new.setHelps(true, helping) }
            context.insert(new)
            page = new
        }
        guard let page, page.items != items || page.answers != answers || page.smallTry != smallTry else { return }
        page.items = items
        page.answers = answers
        page.smallTry = smallTry
        page.updatedAt = Date()
    }

    /// Only today's picture does. An older one is a record of its day.
    private var movesWheel: Bool {
        guard activity.id == Activity.whereIStand.id, !isWritten else { return false }
        guard let page, page.keptAt != nil else { return true }
        return !pages.contains { $0.activityRaw == activity.id && $0.startedAt > page.startedAt }
    }

    private func keepLine() {
        guard isReady, !isWritten, let area = activity.area else { return }
        LifeLines.shared.set(lifeLine, for: area)
    }

    private func keep(carrying: Bool) {
        dictation.release()
        dropOldChoices()
        write()
        keepLine()
        if let page, page.keptAt == nil { page.keptAt = Date() }
        if let home, !smallTry.trimmed.isEmpty, home.step != smallTry.trimmed {
            home.answer(smallTry.trimmed, to: .step, question: activity.smallTryQuestion, again: again)
        }
        if carrying { nextIntention = smallTry.trimmed }
        try? context.save()
        if page != nil { Reminders.shared.markHere() }
        // One that began on a page went back there. Anything else can go on,
        // and it's asked once for each small thing.
        if let page, home == nil, page.canKeepGoing, smallTry.trimmed != keptTry { stage = .kept } else { dismiss() }
    }
}

// MARK: - Pieces

/// What an activity is for, before it begins.
private struct ActivityIntro: View {
    let activity: Activity

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            PrincipleIcon(symbol: activity.symbol, size: 52)
            VStack(alignment: .leading, spacing: 10) {
                Text(activity.title).font(.lfDisplay)
                Text(activity.summary).font(.lfTitle3).foregroundStyle(.secondary).lineSpacing(3)
            }
            fact("Good for", activity.goodFor)
            fact("What you do", activity.whatYouDo)
            fact("What you leave with", activity.whatYouLeaveWith)
        }
        .padding(.top, 8)
    }

    private func fact(_ label: String, _ words: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).eyebrow()
            Text(words).font(.lfBody).lineSpacing(4)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Types or speaks the next card.
private struct CardAdder: View {
    let prompt: String
    let dictation: Dictation
    let add: (String) -> Void

    @State private var words = ""
    @State private var id = UUID()
    @FocusState private var isTyping: Bool

    private var isListening: Bool { dictation.owner == id && dictation.isListening }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                TextField("New card", text: $words, prompt: Text(prompt))
                    .textFieldStyle(.plain)
                    .labelsHidden()
                    .font(.lfBody)
                    .focused($isTyping)
                    .onSubmit { place() }
                Button(isListening ? "Stop" : "Dictate", systemImage: isListening ? "stop.fill" : "mic.fill") {
                    if isListening { dictation.release() } else { Task { await dictation.start(appendingTo: words, owner: id) } }
                }
                .symbolEffect(.pulse, isActive: isListening)
                Button("Add the card", systemImage: "plus.circle.fill") { place() }
                    .disabled(words.trimmed.isEmpty)
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .padding(14)
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(isListening ? Theme.ink : Theme.line, lineWidth: 1))
            if dictation.owner == id, let message = dictation.errorMessage {
                Text(message).font(.lfCaption).foregroundStyle(.secondary)
            }
        }
        .onChange(of: dictation.transcript) { _, new in
            if dictation.owner == id { words = new }
        }
    }

    private func place() {
        guard !words.trimmed.isEmpty else { return }
        dictation.release()
        withAnimation { add(words.trimmed) }
        words = ""
        isTyping = true
    }
}

/// The tapped card: reword it, move it or take it off.
private struct CardEditor: View {
    @Binding var item: PageItem
    let board: Board
    let color: Color
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            TextField("Card", text: $item.text, axis: .vertical)
                .textFieldStyle(.plain)
                .labelsHidden()
                .font(.lfBody)
                .lineLimit(1...4)
            if !board.moves(for: item).isEmpty {
                Menu("Move") {
                    ForEach(board.moves(for: item)) { choice in
                        Button(choice.title) { withAnimation { item = choice.item } }
                    }
                }
                .menuStyle(.button)
                .fixedSize()
            }
            Button("Remove", systemImage: "trash", action: remove).labelStyle(.iconOnly)
        }
        .buttonStyle(.borderless)
        .padding(14)
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(color, lineWidth: 1.5))
    }
}

/// One choice in the person's own words.
private struct PickRow: View {
    let words: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                AreaWords(words: words).font(.lfBody).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if isOn { Image(systemName: "checkmark").fontWeight(.medium).foregroundStyle(Theme.tealLabel) }
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(isOn ? Theme.tealLabel : Theme.line, lineWidth: isOn ? 1.5 : 1))
            .contentShape(RoundedRectangle(cornerRadius: 15))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Something they've already said, ready to become a card.
private struct StarterRow: View {
    let words: String
    let when: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    if let when { Text(when).font(.lfCaption).foregroundStyle(.secondary) }
                    Text(words).font(.lfBody).lineSpacing(3).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "plus").foregroundStyle(Theme.tealLabel)
            }
            .foregroundStyle(Theme.ink)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(SoftFill())
            .contentShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Puts it on the board")
    }
}

/// The page before this one, closed until they want to look.
private struct LastTime: View {
    let page: WorkbookPage
    @State private var isOpen = false

    var body: some View {
        DisclosureGroup("Last time, " + page.startedAt.formatted(.dateTime.month(.wide).day()), isExpanded: $isOpen) {
            PageContents(page: page).padding(.top, 14)
        }
        .font(.lfCallout)
        .padding(.top, 8)
    }
}

/// Everything on a page: the picture they made, then the words.
struct PageContents: View {
    let page: WorkbookPage

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            if !page.items.isEmpty {
                BoardView.picture(page.activity.board, page.items)
                // A set-down list already says it on the board.
                if case .clearing = page.activity.board {} else if let reading = page.activity.board.reading(page.items) {
                    Quoted(words: reading.words, note: reading.note)
                }
            }
            ForEach(page.answers.filter { !$0.text.trimmed.isEmpty }) { answer in
                VStack(alignment: .leading, spacing: 8) {
                    Text(answer.label).eyebrow()
                    Text(answer.question).font(.lfBodyMedium)
                    AreaWords(words: answer.text).font(.lfBody).lineSpacing(4).textSelection(.enabled)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Words from earlier, with a line beside them and a note on where they're from.
struct Quoted: View {
    let words: String
    let note: String

    /// The area's own, when the words are one.
    private var color: Color { AreaStore.shared.area(named: words).map { Theme.area($0).label } ?? Theme.tealLabel }

    var body: some View {
        HStack(spacing: 14) {
            Rectangle().fill(color).frame(width: 2)
            VStack(alignment: .leading, spacing: 4) {
                Text(note).font(.lfCaption).foregroundStyle(.secondary)
                Text(words).font(.lfBody).lineSpacing(3)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}
