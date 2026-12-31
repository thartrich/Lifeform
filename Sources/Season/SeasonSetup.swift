import SwiftData
import SwiftUI

/// Naming a season, one short question at a time: a part of life, the season
/// they're in there, then what they carry through it. Any of it can be left
/// empty, and everything after the name can come later.
enum SeasonStep: Hashable, CaseIterable {
    case part, name, principles, declaration, mindset, habit, today

    /// Without principles there's no page for them, and nothing says so.
    static func all(hasPrinciples: Bool) -> [SeasonStep] {
        allCases.filter { $0 != .principles || hasPrinciples }
    }

    func next(hasPrinciples: Bool) -> SeasonStep? { step(1, hasPrinciples) }
    func before(hasPrinciples: Bool) -> SeasonStep? { step(-1, hasPrinciples) }

    private func step(_ by: Int, _ hasPrinciples: Bool) -> SeasonStep? {
        let all = Self.all(hasPrinciples: hasPrinciples)
        guard let index = all.firstIndex(of: self), all.indices.contains(index + by) else { return nil }
        return all[index + by]
    }
}

/// One step of naming a season. The first setup and a new season share it.
struct SeasonStepPage: View {
    let step: SeasonStep
    @Binding var draft: SeasonDraft
    /// A declaration the last season closed without.
    var carried = ""
    /// The habit growing now, if there is one.
    var growing: Habit?
    /// It's already this season's.
    var isItsHabit = false
    let dictation: Dictation

    @Environment(\.principleStore) private var store

    private var home: String { draft.areas.first.map { AreaStore.shared.name(of: $0) } ?? "" }
    private var chosen: [Principle] { draft.principleIDs.compactMap { store.principle(id: $0) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            switch step {
            case .part:
                title("Which part of your life do you want to design?", "Choose the one that's asking for you now. The others are still here.")
                AreaPicker(selection: $draft.areas, isSingle: true)
            case .name:
                title(home.isEmpty ? "What season are you in?" : "What season are you in with \(home)?",
                      "A season is what you're working on in your life for this time. It lasts a few months, up to a year.")
                LineField(label: "What would you call it?", prompt: "A few words for this time", text: $draft.name)
                LengthPicker(end: $draft.roughEnd)
            case .principles:
                title("What will this season live out?", "One or two of your principles. The rest are still yours.")
                LivesOutPicker(ids: $draft.principleIDs)
            case .declaration:
                title("How do you want to feel?", "Say it as if it's already true. This is your declaration, and it leads the season.")
                DeclarationFields(words: $draft.lookingOutFor, carried: carried, dictation: dictation)
                LineField(label: "When did you last feel a bit like that?", prompt: "Where you were, or what you were doing", text: $draft.lastFelt)
            case .mindset:
                title(chosen.isEmpty ? "What would help you to hear on a hard day?" : "How would you say that to yourself on a hard day?",
                      "This is your mindset, one line to carry. It should still be true on a day you do nothing.")
                ForEach(chosen) { Quoted(words: $0.line.isEmpty ? $0.title : $0.line, note: $0.title) }
                if !draft.lookingOutFor.trimmed.isEmpty { Quoted(words: draft.lookingOutFor.trimmed, note: "How you want to feel") }
                AnswerField(text: $draft.mindset, dictation: dictation, compact: true)
            case .habit:
                title("What's one tiny thing that could give you a little of that?", "This is your micro habit. It follows a moment your day already has.")
                if !draft.lastFelt.trimmed.isEmpty { Quoted(words: draft.lastFelt.trimmed, note: "When you last felt a bit like that") }
                SeasonHabitFields(draft: $draft.habit, growing: growing, isItsHabit: isItsHabit)
            case .today:
                title("How do you feel today?", "A word or two, however it is. It's where the season starts from.")
                AnswerField(text: $draft.feltToday, dictation: dictation, compact: true)
            }
        }
    }

    private func title(_ words: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(words).font(.lfTitle).lineSpacing(4).accessibilityAddTraits(.isHeader)
            Text(detail).font(.lfCallout).foregroundStyle(.secondary).lineSpacing(3)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Three lengths, or words of their own.
struct LengthPicker: View {
    @Binding var end: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("How long might it last?").font(.lfBodyMedium)
            VStack(spacing: 8) {
                ForEach(SeasonLength.allCases) { length in
                    let month = length.end(from: Date())
                    ChoiceRow(title: length.title, detail: "Through \(month)", isOn: end == month) { end = end == month ? "" : month }
                }
            }
            LineField(label: "Or in your own words", prompt: "Until the move, or when the days get long", text: $end)
            Text("It's only a guess. Nothing ends until you say so.").font(.lfCallout).foregroundStyle(.secondary)
        }
    }
}

/// The part of life a season lives in, and any others it touches.
struct HomePicker: View {
    @Binding var areas: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Which part of your life is it for?").font(.lfBodyMedium)
                AreaPicker(selection: Binding { Array(areas.prefix(1)) } set: { picked in
                    // Letting go of the first leaves the next one as its home.
                    guard let home = picked.first else { areas = Array(areas.dropFirst()); return }
                    areas = [home] + areas.filter { $0 != home }
                }, isSingle: true)
            }
            if let home = areas.first {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Does it touch any others?").font(.lfBodyMedium)
                    AreaPicker(selection: Binding { Array(areas.dropFirst()) } set: { areas = [home] + $0.filter { $0 != home } })
                }
            }
        }
    }
}

/// The declaration, with one from last season to bring along.
struct DeclarationFields: View {
    @Binding var words: String
    var carried = ""
    let dictation: Dictation

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            AnswerField(text: $words, dictation: dictation, compact: true)
            if !carried.isEmpty, words.trimmed.isEmpty {
                Text("From last season: “\(carried)”").font(.lfCallout).lineSpacing(3)
                Button("Bring it along") { words = carried }.buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        }
    }
}

/// One or two of what they live by. A third takes the place of the first.
struct LivesOutPicker: View {
    @Binding var ids: [String]

    @Environment(\.principleStore) private var store
    @State private var sheet: PrincipleSheet?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 8) {
                ForEach(store.all) { principle in
                    let isOn = ids.contains(principle.id)
                    ChoiceRow(title: principle.title, detail: isOn ? principle.line : "", isOn: isOn) {
                        if isOn { ids.removeAll { $0 == principle.id } } else { ids = Array((ids + [principle.id]).suffix(2)) }
                    }
                }
            }
            Button(store.all.isEmpty ? "Add a principle" : "Add another principle") { sheet = .add }
                .buttonStyle(OutlineButtonStyle(isSmall: true))
        }
        .animation(.easeInOut(duration: 0.2), value: ids)
        .sheet(item: $sheet) { sheet in
            PrincipleSheetView(sheet: sheet) { ids = Array((ids + [$0.id]).suffix(2)) }
        }
    }
}

// MARK: - The tiny habit

/// A season's habit before it's kept.
struct HabitDraft: Equatable {
    /// What to do about one that's already growing, since one grows at a time.
    enum Plan: Equatable { case carry, replace, leave }

    var moment = ""
    var action = ""
    var plan: Plan?

    var isWhole: Bool { !moment.trimmed.isEmpty && !action.trimmed.isEmpty }
    var words: String { moment + " " + action }

    /// Grows it on a page of its own that helps with the season.
    @MainActor
    func keep(for season: Season, in context: ModelContext) {
        let notes = (try? context.fetch(FetchDescriptor<Note>())) ?? []
        guard SeasonHelp.habit(of: season, in: notes) == nil else { return }
        if let growing = Habit.growing(in: notes) {
            switch plan {
            case .carry:
                growing.setHelps(true, season)
                return
            case .replace: if isWhole { growing.pauseHabit() }
            case .leave, nil: return
            }
        }
        guard isWhole else { return }
        let page = Note(action.trimmed)
        page.areas = season.areas
        page.keepGoing()
        page.setHelps(true, season)
        page.beginHabit(moment: moment.trimmed, action: action.trimmed)
        context.insert(page)
    }
}

struct SeasonHabitFields: View {
    @Binding var draft: HabitDraft
    let growing: Habit?
    var isItsHabit = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if let growing, isItsHabit {
                Quoted(words: growing.words, note: "Growing in this season")
            } else if let growing {
                Quoted(words: growing.words, note: "Growing now. One habit grows at a time")
                VStack(spacing: 8) {
                    ChoiceRow(title: "It's part of this season", isOn: draft.plan == .carry) { draft.plan = .carry }
                    ChoiceRow(title: "Pause it, and begin another", detail: "It waits on its page", isOn: draft.plan == .replace) { draft.plan = .replace }
                    ChoiceRow(title: "Leave it as it is", detail: "The season goes on without a habit for now", isOn: draft.plan == .leave) { draft.plan = .leave }
                }
                if draft.plan == .replace { fields }
            } else {
                fields
            }
        }
        .animation(.easeInOut(duration: 0.2), value: draft.plan)
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 20) {
            HabitFields(moment: $draft.moment, action: $draft.action, follows: "What could follow it, even on your worst day?")
            HabitSentence(moment: draft.moment, action: draft.action)
        }
    }
}

/// Gives a season its habit later on.
struct SeasonHabitView: View {
    let season: Season

    @Environment(\.modelContext) private var context
    @Query private var notes: [Note]
    private let kept: () -> Void
    @State private var draft: HabitDraft

    /// `action` is something they said that it can begin with.
    init(season: Season, action: String = "", kept: @escaping () -> Void = {}) {
        self.season = season
        self.kept = kept
        _draft = State(initialValue: HabitDraft(action: action))
    }

    var body: some View {
        EditorSheet(title: "A micro habit", canSave: draft.isWhole || draft.plan == .carry) {
            draft.keep(for: season, in: context)
            try? context.save()
            Reminders.shared.markHere()
            kept()
        } content: {
            VStack(alignment: .leading, spacing: 24) {
                Text("One tiny thing that could give you a little of how you want to feel.").font(.lfCallout).foregroundStyle(.secondary).lineSpacing(3)
                if !season.lastFelt.isEmpty { Quoted(words: season.lastFelt, note: "When you last felt a bit like that") }
                SeasonHabitFields(draft: $draft, growing: Habit.growing(in: notes)?.habit)
            }
        }
    }
}

// MARK: - A new season

struct SeasonSetupView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.principleStore) private var store
    @Query private var seasons: [Season]
    @Query private var notes: [Note]
    private let begun: () -> Void
    @State private var draft: SeasonDraft
    @State private var step: SeasonStep
    @State private var showsCare = false
    @State private var dictation = Dictation()

    /// Both are things they said: how they want to feel, and one tiny thing.
    init(name: String = "", area: String? = nil, declaration: String = "", action: String = "", begun: @escaping () -> Void = {}) {
        self.begun = begun
        var draft = SeasonDraft()
        draft.name = name
        draft.areas = area.map { [$0] } ?? []
        draft.lookingOutFor = declaration
        draft.habit.action = action
        _draft = State(initialValue: draft)
        // Begun from a part of life, so that's already said.
        _step = State(initialValue: area == nil ? .part : .name)
    }

    private var steps: [SeasonStep] { SeasonStep.all(hasPrinciples: !store.all.isEmpty) }
    private var next: SeasonStep? { step.next(hasPrinciples: !store.all.isEmpty) }
    private var before: SeasonStep? { step.before(hasPrinciples: !store.all.isEmpty) }

    var body: some View {
        MonthScreen {
            if showsCare {
                CareCard { dismiss() }
            } else {
                SeasonStepPage(step: step, draft: $draft, carried: SeasonHelp.carried(from: seasons),
                               growing: Habit.growing(in: notes)?.habit, dictation: dictation)
            }
        } top: {
            HStack {
                Button("Cancel", systemImage: "xmark") { dismiss() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .keyboardShortcut(.cancelAction)
                Spacer()
                ProgressDots(current: steps.firstIndex(of: step) ?? 0, total: steps.count)
                Spacer()
                Color.clear.frame(width: 24, height: 24)
            }
        } bottom: {
            if !showsCare {
                StepButtons(out: before == nil ? "" : "Back") {
                    if let before { go(to: before) }
                } main: {
                    Button(next == nil ? "Begin the season" : "Next", action: forward)
                        .buttonStyle(InkButtonStyle(isSmall: true))
                        .disabled(next == nil && draft.isEmpty)
                } other: {
                    // The rest can come later, on the season's page.
                    if next != nil, step != .part, !draft.name.trimmed.isEmpty {
                        Button("Begin now", action: begin).buttonStyle(OutlineButtonStyle(isSmall: true))
                    }
                }
            }
        }
        .animation(.easeInOut(duration: 0.3), value: step)
        .interactiveDismissDisabled(!draft.isEmpty)
        .onDisappear { dictation.release() }
    }

    private func go(to next: SeasonStep) {
        dictation.release()
        step = next
    }

    private func forward() {
        if let next { go(to: next) } else { begin() }
    }

    private func begin() {
        dictation.release()
        SeasonPage.begin(draft, context)
        Reminders.shared.markHere()
        begun()
        if draft.needsCare { showsCare = true } else { dismiss() }
    }
}
