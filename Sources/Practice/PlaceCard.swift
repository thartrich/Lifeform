import SwiftData
import SwiftUI

/// What was done with someone's words, and how to take it back.
struct Kept {
    let message: String
    var undo: (() -> Void)?
    /// Only for a note, which can become more.
    var keepGoing: (() -> Void)?
    /// Only for a milestone, which shows how it came to be.
    var see: (() -> Void)?
}

/// Their words, exactly as they said them, and where they could go. Apple
/// Intelligence may pick one first. Lifeform doesn't answer, and nothing moves
/// until the person says so.
struct PlaceCard: View {
    let note: Note
    let season: Season?
    let places: [Place]
    /// Just sent, so a clear guess can take it straight there. Never for words
    /// they've taken back or left waiting.
    let canSettle: Bool
    /// It's a page now, and the first question comes next.
    let begin: () -> Void
    let kept: (Kept) -> Void
    let edit: () -> Void
    /// The commitment and the activities open on screens of their own.
    let changeForm: () -> Void
    let start: (Activity) -> Void

    /// Held here so nothing is read from the note once it's gone.
    private let words: String

    @Environment(\.modelContext) private var context
    @State private var place: Place?
    @State private var areas: [String]
    @State private var lineAreas: [String] = []
    @State private var activity: Activity?
    @State private var reading: Reading = .waiting
    /// Once the person has chosen, a late guess stays out of the way.
    @State private var hasChosen = false
    @State private var showsDetail = false
    @Query(sort: \Note.createdAt, order: .reverse) private var notes: [Note]
    @State private var milestone: MilestoneDraft
    @State private var hasMatched = false

    private enum Reading: Equatable {
        case waiting, reading
        /// Still reading, and it's taking a while.
        case slow
        case guessed(String)
        /// Ready to choose, with the reason there's no guess.
        case none(String?)
        case missed(Miss)
    }

    init(note: Note, season: Season?, place: Place?, places: [Place], canSettle: Bool, begin: @escaping () -> Void, kept: @escaping (Kept) -> Void, edit: @escaping () -> Void,
         changeForm: @escaping () -> Void, start: @escaping (Activity) -> Void) {
        self.note = note
        self.season = season
        self.places = places
        self.canSettle = canSettle
        self.begin = begin
        self.kept = kept
        self.edit = edit
        self.changeForm = changeForm
        self.start = start
        words = note.text
        _place = State(initialValue: place)
        _areas = State(initialValue: note.areas)
        _milestone = State(initialValue: MilestoneDraft(words: note.text, areas: note.areas))
    }

    private var keepTitle: String {
        switch place {
        case .form, .activity: "Open it"
        case .page: "Keep going"
        case .milestone: "Mark it"
        default: "Keep it"
        }
    }

    private var isReady: Bool {
        switch place {
        case nil: false
        case .page, .note, .milestone, .form: true
        case .line: !lineAreas.isEmpty
        case .activity: activity != nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("“\(words)”").font(.lfTitle3).lineSpacing(4).textSelection(.enabled)
            status
            VStack(alignment: .leading, spacing: 0) {
                ForEach(places) { option in
                    Rectangle().fill(Theme.line).frame(height: 1)
                    row(option)
                    if place == option { more(option) }
                }
            }
            StepButtons(out: "Don't keep", leave: drop) {
                Button(keepTitle, action: keep)
                    .buttonStyle(.ink)
                    .disabled(!isReady)
            } other: {
                // Once they've said more, it isn't one line to change.
                if note.said.isEmpty { Button("Edit", action: edit).buttonStyle(.outline) }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(FieldSurface(isActive: true))
        .animation(.easeInOut(duration: 0.2), value: place)
        .task { await read() }
        .onChange(of: place, initial: true) { _, place in if place == .milestone { match() } }
    }

    // MARK: The guess

    @ViewBuilder
    private var status: some View {
        VStack(alignment: .leading, spacing: 6) {
            switch reading {
            case .waiting, .reading:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Finding where this belongs. You can choose now, too.")
                }
            case .slow:
                Text("Where should this go?")
                Text("Apple Intelligence is taking longer than usual. You can choose now, or give it a moment.").font(.lfCaption)
            case .guessed(let words):
                Label("Looks like \(words). Is that right?", systemImage: "sparkles")
            case .none(let reason):
                Text("Where should this go?")
                if let reason { Text(reason).font(.lfCaption) }
            case .missed(let miss):
                Text("Where should this go?")
                Text(miss.message).font(.lfCaption)
                HStack(spacing: 16) {
                    Button("Try again") {
                        showsDetail = false
                        reading = .waiting
                        Task { await read() }
                    }
                    Button(showsDetail ? "Hide details" : "Details") { showsDetail.toggle() }
                }
                .font(.lfCaption)
                .buttonStyle(.borderless)
                .foregroundStyle(Theme.tealLabel)
                if showsDetail { Text(miss.detail).font(.lfCaption).textSelection(.enabled) }
            }
        }
        .font(.lfCallout)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func read() async {
        guard reading == .waiting else { return }
        if Care.isNeeded(for: words) {
            reading = .none(nil)
            return
        }
        if let reason = Placer.unavailableReason {
            reading = .none(Assist.shared.isOn ? reason : nil)
            return
        }
        reading = .reading
        let clock = Task {
            try? await Task.sleep(for: .seconds(12))
            if !Task.isCancelled, reading == .reading { reading = .slow }
        }
        let answer = await Placer.guess(words, places: places, season: season)
        clock.cancel()
        let guess: Guess
        switch answer {
        case .success(let found): guess = found
        case .failure(let miss):
            reading = .missed(miss)
            return
        }
        let suggested = guess.activityID.flatMap { id in Activity.offered.first { $0.id == id } }
        // A place picked ahead with the plus stays. The guess only fills in the rest.
        guard !hasChosen, place == nil || place == guess.place else {
            reading = .none(nil)
            return
        }
        place = guess.place
        if let area = guess.area {
            if guess.place == .line, lineAreas.isEmpty { lineAreas = [area] }
            if guess.place == .note || guess.place == .page, areas.isEmpty { areas = [area] }
            if guess.place == .milestone, milestone.areas.isEmpty { milestone.areas = [area] }
        }
        if activity == nil { activity = suggested }
        note.opensWithFeeling = guess.isFeeling
        if canSettle, guess.isClear, isReady {
            keep()
            return
        }
        reading = .guessed(guess.place.looksLike(area: guess.area.map { AreaStore.shared.name(of: $0) },
                                                 activity: suggested?.title))
    }

    private func row(_ option: Place) -> some View {
        Button {
            place = option
            hasChosen = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: place == option ? "largecircle.fill.circle" : "circle")
                    .font(.lfTitle3)
                    .foregroundStyle(place == option ? Theme.tealLabel : Color.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.title).font(.lfBodyMedium)
                    Text(option.detail).font(.lfCallout).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Theme.ink)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(place == option ? .isSelected : [])
    }

    /// What's left to say about the chosen place.
    @ViewBuilder
    private func more(_ option: Place) -> some View {
        switch option {
        case .page:
            under("Which part of life is it for? You can choose later.") { AreaPicker(selection: $areas) }
        case .note:
            under("What is it about? Leave it open if you like.") { AreaPicker(selection: $areas) }
        case .milestone:
            MilestoneFields(draft: $milestone, pages: pages).padding(.bottom, 16)
        case .line:
            under(replaced) { AreaPicker(selection: $lineAreas, isSingle: true) }
        case .activity:
            under(activity?.summary ?? "Which one?") { activityMenu }
        case .form:
            EmptyView()
        }
    }

    private func under<Content: View>(_ text: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            content()
            Text(text).font(.lfCallout).foregroundStyle(.secondary).lineSpacing(3)
        }
        .padding(.bottom, 16)
    }

    private var replaced: String {
        guard let area = lineAreas.first else { return "Which part?" }
        let line = LifeLines.shared.line(for: area).trimmed
        return line.isEmpty ? "It's open for now." : "Replaces “\(line)”"
    }

    private var activityMenu: some View {
        Menu {
            ForEach(Activity.Need.allCases) { need in
                let found = Activity.offered.filter { $0.need == need }
                if !found.isEmpty {
                    Section(need.rawValue) {
                        ForEach(found) { each in
                            Button(each.title, systemImage: each.symbol) { activity = each }
                        }
                    }
                }
            }
        } label: {
            HStack {
                Text(activity?.title ?? "Choose")
                Spacer(minLength: 12)
                Image(systemName: "chevron.up.chevron.down").font(.lfCaption)
            }
            .foregroundStyle(Theme.ink)
            .padding(14)
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.line, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
    }

    // MARK: Keeping

    private func keep() {
        switch place {
        case .page: keepPage()
        case .note: keepNote()
        case .milestone: mark()
        case .line: keepLine()
        case .form: changeForm()
        case .activity: if let activity { start(activity) }
        case nil: break
        }
    }

    private func keepPage() {
        note.areas = areas
        note.keepGoing()
        try? context.save()
        Reminders.shared.markHere()
        begin()
    }

    private func keepNote() {
        note.areas = areas
        note.keptAt = Date()
        try? context.save()
        Reminders.shared.markHere()
        // Read now: this card is gone by the time either is tapped.
        let (note, context, begin) = (note, context, begin)
        let names = AreaStore.shared.names(of: areas)
        kept(Kept(message: names.isEmpty ? "Kept in Look back." : "Kept in Look back, under \(names).", undo: {
            // It may have been deleted from the Log since.
            guard !note.isDeleted, note.modelContext != nil else { return }
            note.keptAt = nil
            try? context.save()
        }, keepGoing: {
            guard !note.isDeleted, note.modelContext != nil else { return }
            note.keepGoing()
            try? context.save()
            begin()
        }))
    }

    private var pages: [Note] { notes.filter { $0.isPage && !$0.key.isEmpty } }

    /// Fills in the page that shares their words, once. It's theirs to change.
    private func match() {
        guard !hasMatched else { return }
        hasMatched = true
        let found = MilestoneDraft(words: words, areas: milestone.areas.isEmpty ? areas : milestone.areas, pages: pages)
        milestone = found
    }

    private func mark() {
        let page = milestone.isTheOne ? pages.first { $0.key == milestone.pageKey } : nil
        let ahead = page?.lookingOutFor ?? ""
        milestone.apply(to: note, pages: pages)
        try? context.save()
        Reminders.shared.markHere()
        let (note, context) = (note, context)
        kept(Kept(message: note.milestoneOf.isEmpty ? "Marked in Look back." : "Marked on its page and in Look back.", undo: {
            guard !note.isDeleted, note.modelContext != nil else { return }
            note.stopBeingMilestone()
            note.keptAt = nil
            if let page, !page.isDeleted, page.lookingOutFor.isEmpty { page.lookingOutFor = ahead }
            try? context.save()
        }, see: { if note.modelContext != nil { AppState.shared.openMilestone(note) } }))
    }

    private func keepLine() {
        guard let area = lineAreas.first else { return }
        let before = LifeLines.shared.line(for: area)
        LifeLines.shared.set(words, for: area)
        let bringBack = takeAway()
        Reminders.shared.markHere()
        kept(Kept(message: "Now your line for \(AreaStore.shared.name(of: area)).", undo: {
            LifeLines.shared.set(before, for: area)
            bringBack()
        }))
    }

    private func drop() {
        kept(Kept(message: "Let go.", undo: takeAway()))
    }

    /// Removes the note and returns the way to have it back.
    private func takeAway() -> () -> Void {
        let words = words
        let date = note.createdAt
        let said = note.said
        context.delete(note)
        try? context.save()
        return {
            let back = Note(words, createdAt: date)
            back.said = said
            context.insert(back)
            try? context.save()
        }
    }
}
