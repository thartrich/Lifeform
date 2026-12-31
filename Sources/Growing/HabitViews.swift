import SwiftData
import SwiftUI

/// Two circles, one for the moment and one for the habit. They close in as it
/// happens without thinking. They move only when the person says so.
struct TwoCircles: View {
    let ease: Habit.Ease?
    let color: Color

    private var apart: CGFloat {
        switch ease {
        case nil, .notReally: 62
        case .sometimes: 34
        case .justHappens: 7
        }
    }

    private var words: String {
        switch ease {
        case nil, .notReally: "Two circles, just apart"
        case .sometimes: "Two circles, overlapping"
        case .justHappens: "Two circles, almost one"
        }
    }

    private func circle(_ x: CGFloat) -> some View {
        Circle()
            .fill(color.opacity(0.2))
            .overlay(Circle().strokeBorder(color, lineWidth: 1.5))
            .frame(width: 104, height: 104)
            .offset(x: x)
    }

    var body: some View {
        ZStack {
            circle(-apart)
            circle(apart)
        }
        .frame(maxWidth: .infinity, minHeight: 116)
        .animation(.easeInOut(duration: 0.6), value: ease)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(words)
    }
}

/// The circles with the person's own words under each.
struct HabitPicture: View {
    let habit: Habit
    let area: String?

    var body: some View {
        VStack(spacing: 12) {
            TwoCircles(ease: habit.ease, color: area.map { Theme.area($0).label } ?? Theme.tealLabel)
            HStack(alignment: .top, spacing: 18) {
                label("After", Habit.plain(habit.moment, without: ["after ", "when "]))
                label("Then", Habit.plain(habit.action, without: ["then "]))
            }
            .frame(maxWidth: 380)
        }
        .frame(maxWidth: .infinity)
    }

    private func label(_ title: String, _ words: String) -> some View {
        VStack(spacing: 3) {
            Text(title).font(.lfCaption).foregroundStyle(.secondary)
            Text(words).font(.lfBodyMedium).lineSpacing(2)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}

/// The two halves of a habit. The words are kept as they're typed.
struct HabitFields: View {
    @Binding var moment: String
    @Binding var action: String

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            LineField(label: "What already happens every day?", prompt: "After I…", text: $moment)
            LineField(label: "What's the smallest version, for your worst day?", prompt: "Something you could still do then", text: $action)
        }
        // They finish one sentence, so neither begins with a capital.
        #if os(iOS)
        .textInputAutocapitalization(.never)
        #endif
    }
}

/// How the habit reads, once both halves are there.
private struct HabitSentence: View {
    let moment: String
    let action: String

    var body: some View {
        if !moment.trimmed.isEmpty, !action.trimmed.isEmpty {
            Quoted(words: Habit(moment: moment.trimmed, action: action.trimmed, since: Date(), formSince: Date()).words, note: "How it reads")
        }
    }
}

/// What the page knows that may help find the smallest size.
private struct HabitHints: View {
    let note: Note
    @Query(sort: \Season.startedAt, order: .reverse) private var seasons: [Season]

    private var smallest: String {
        seasons.first { $0.endedAt == nil && !note.key.isEmpty && $0.pageKey == note.key }?.smallest.trimmed ?? ""
    }

    var body: some View {
        if !note.step.isEmpty { Quoted(words: note.step, note: "The step you tried") }
        if !smallest.isEmpty { Quoted(words: smallest, note: "Still counts, for this season's commitment") }
    }
}

// MARK: - On Today

/// One line on Today, to tap or to leave. A day without a tap says nothing.
struct HabitLine: View {
    let note: Note
    @Environment(\.modelContext) private var context

    var body: some View {
        if let habit = note.habit {
            HStack(spacing: 14) {
                if habit.isDone() {
                    Text("Done for today.").foregroundStyle(.secondary)
                    Button("Undo") { tap(false) }
                        .buttonStyle(.borderless)
                        .foregroundStyle(Theme.tealLabel)
                    Spacer(minLength: 0)
                } else {
                    Button { AppState.shared.openPage(note) } label: {
                        Text(habit.words)
                            .lineSpacing(3)
                            .multilineTextAlignment(.leading)
                            .foregroundStyle(Theme.ink)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens its page")
                    Spacer(minLength: 0)
                    Button("Did it") { tap(true) }.buttonStyle(OutlineButtonStyle(isSmall: true))
                }
            }
            .font(.lfCallout)
            .frame(minHeight: 40)
            .padding(.vertical, 12)
            .padding(.horizontal, 6)
            .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
        }
    }

    private func tap(_ isDone: Bool) {
        withAnimation { note.tapped(isDone) }
        try? context.save()
        // Today's reminder has nothing left to say about it.
        Reminders.shared.markHere()
    }
}

// MARK: - The questions

/// Making a habit, and the question that comes back about it. It takes the
/// place of the page's own question, one thing at a time.
struct HabitCard: View {
    enum Step: Equatable {
        case make, ask, easier, help
        case reshape(Habit.Change)
        case mine(since: Date)
        case letGo(String)
    }

    let note: Note
    /// Called when it's over, with true for words that may mean danger.
    let done: (_ needsCare: Bool) -> Void

    @Environment(\.modelContext) private var context
    @State private var step: Step
    @State private var moment = ""
    @State private var action = ""
    @State private var words = ""
    @State private var dictation = Dictation()

    init(note: Note, start: Step, done: @escaping (_ needsCare: Bool) -> Void) {
        self.note = note
        self.done = done
        _step = State(initialValue: start)
        if start != .make, let habit = note.habit {
            _moment = State(initialValue: habit.moment)
            _action = State(initialValue: habit.action)
        }
    }

    private var isWhole: Bool { !moment.trimmed.isEmpty && !action.trimmed.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            switch step {
            case .make: make
            case .ask: ask
            case .easier: easier
            case .help: help
            case .reshape(let change): reshape(change)
            case .mine(let since): mine(since)
            case .letGo(let habit): gone(habit)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.easeInOut(duration: 0.25), value: step)
        .onDisappear { dictation.release() }
    }

    private func title(_ words: String) -> some View {
        Text(words)
            .font(.lfTitle3.weight(.bold))
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private var current: some View {
        Text(note.habit?.words ?? "")
            .font(.lfBodyMedium)
            .lineSpacing(3)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(SoftFill())
    }

    private var make: some View {
        VStack(alignment: .leading, spacing: 18) {
            title("Something tiny, after a moment your day already has")
            HabitHints(note: note)
            HabitFields(moment: $moment, action: $action)
            HabitSentence(moment: moment, action: action)
            WrapLayout(spacing: 10) {
                Button("Keep it") {
                    note.beginHabit(moment: moment.trimmed, action: action.trimmed)
                    finish()
                }
                .buttonStyle(InkButtonStyle(isSmall: true))
                .disabled(!isWhole)
                Button("Not now") { done(false) }.buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        }
    }

    private var ask: some View {
        VStack(alignment: .leading, spacing: 18) {
            current
            title(Habit.question)
            VStack(spacing: 8) {
                ForEach(Habit.Ease.allCases.reversed()) { ease in
                    choice(ease.title, ease == .notReally ? "That's useful to know" : nil) {
                        let next = note.answerHabit(ease)
                        save()
                        switch next {
                        case .easier: step = .easier
                        case .help: step = .help
                        case .mine(let since): step = .mine(since: since)
                        }
                    }
                }
            }
            // Left unanswered, it's offered again tomorrow.
            Button("Not now") {
                if note.isReady() { note.pass() }
                finish()
            }
            .buttonStyle(OutlineButtonStyle(isSmall: true))
        }
    }

    private var easier: some View {
        VStack(alignment: .leading, spacing: 18) {
            current
            title(Habit.easierQuestion)
            AnswerField(text: $words, dictation: dictation, compact: true)
            WrapLayout(spacing: 10) {
                Button("Keep it") {
                    dictation.release()
                    note.tellWhatHelped(words.trimmed)
                    finish(Care.isNeeded(for: words))
                }
                .buttonStyle(InkButtonStyle(isSmall: true))
                .disabled(words.trimmed.isEmpty)
                Button("Skip") { finish() }.buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        }
    }

    private var help: some View {
        VStack(alignment: .leading, spacing: 18) {
            current
            title("What would help?")
            VStack(spacing: 8) {
                choice("Make it smaller", "So small it feels silly") { step = .reshape(.smaller) }
                choice("Tie it to another moment", "One that really does happen every day") { step = .reshape(.moved) }
                choice("Keep it as it is", "A missed day doesn't undo it") { finish() }
                choice("Let it go", "Maybe it isn't yours, or isn't for now") {
                    let habit = note.habit?.words ?? ""
                    note.letHabitGo()
                    save()
                    step = .letGo(habit)
                }
            }
        }
    }

    private func reshape(_ change: Habit.Change) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            current
            switch change {
            case .smaller: LineField(label: "What's so small you'd do it on your worst day?", prompt: "In your own words", text: $action)
            case .moved: LineField(label: "What does happen every day?", prompt: "After I…", text: $moment)
            case .grown, .changed: LineField(label: "What's the next size?", prompt: "Still small", text: $action)
            }
            HabitSentence(moment: moment, action: action)
            WrapLayout(spacing: 10) {
                Button("Keep it") {
                    note.reshapeHabit(moment: moment.trimmed, action: action.trimmed, as: change)
                    finish()
                }
                .buttonStyle(InkButtonStyle(isSmall: true))
                .disabled(!isWhole)
                Button("Leave it as it was") { finish() }.buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        }
        #if os(iOS)
        .textInputAutocapitalization(.never)
        #endif
    }

    private func mine(_ since: Date) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            if let habit = note.habit { HabitPicture(habit: habit, area: note.areas.first) }
            title("It just happens now.")
            Text("You said so on \(since.formatted(.dateTime.month(.wide).day())), too. Lifeform can stop asking.")
                .font(.lfBody)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
            WrapLayout(spacing: 10) {
                Button("It's mine now") {
                    note.keepHabitAsMine()
                    finish()
                }
                .buttonStyle(InkButtonStyle(isSmall: true))
                Button("Let it grow") { step = .reshape(.grown) }.buttonStyle(OutlineButtonStyle(isSmall: true))
                Button("Keep asking") { finish() }.buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        }
    }

    private func gone(_ habit: String) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            title("That's fine.")
            Text("“\(habit)” leaves Today. What you said stays on its page, and you can grow something else whenever you like.")
                .font(.lfBody)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
            Button("Done") { finish() }.buttonStyle(OutlineButtonStyle(isSmall: true))
        }
    }

    private func choice(_ title: String, _ detail: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.lfBodyMedium)
                if let detail { Text(detail).font(.lfCallout).foregroundStyle(.secondary) }
            }
            .multilineTextAlignment(.leading)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(Theme.line, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 15))
        }
        .buttonStyle(.plain)
    }

    private func save() {
        try? context.save()
        Reminders.shared.markHere()
    }

    private func finish(_ needsCare: Bool = false) {
        save()
        done(needsCare || Care.isNeeded(for: moment + " " + action))
    }
}

// MARK: - On its page

/// The habit growing on a page.
struct GrowingHabit: View {
    let note: Note
    let habit: Habit
    /// Another page's, when that one is growing instead.
    let other: Note?
    let change: () -> Void

    @Environment(\.modelContext) private var context

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(note.isGrowing ? "Growing" : "A habit, paused").eyebrow()
            VStack(spacing: 18) {
                HabitPicture(habit: habit, area: note.areas.first)
                if note.isGrowing { growing } else { paused }
            }
            .padding(18)
            .frame(maxWidth: .infinity)
            .modifier(SoftFill())
        }
    }

    private var growing: some View {
        VStack(spacing: 16) {
            VStack(spacing: 8) {
                Picker("Does it happen without thinking?", selection: ease) {
                    ForEach(Habit.Ease.allCases) { Text($0.title).tag(Habit.Ease?.some($0)) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 380)
                Text(caption)
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            WrapLayout(spacing: 10) {
                Button("Change it", action: change).buttonStyle(OutlineButtonStyle(isSmall: true))
                Button("It's mine now") {
                    withAnimation { note.keepHabitAsMine() }
                    save()
                }
                .buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        }
    }

    private var paused: some View {
        VStack(spacing: 14) {
            waiting
            Button("Let it go") {
                withAnimation { note.letHabitGo() }
                save()
            }
            .buttonStyle(.borderless)
            .font(.lfCallout)
            .foregroundStyle(Theme.tealLabel)
        }
    }

    @ViewBuilder
    private var waiting: some View {
        if !note.isUnderway {
            Text("It waits here with its page.").font(.lfCallout).foregroundStyle(.secondary)
        } else if let other, let words = other.habit?.words {
            Text("One habit grows at a time, and “\(words)” is growing now.")
                .font(.lfCallout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        } else {
            Button("Grow it again") {
                withAnimation { note.resumeHabit() }
                save()
            }
            .buttonStyle(OutlineButtonStyle(isSmall: true))
        }
    }

    private var caption: String {
        let asked = habit.easeOn.map { "Does it happen without thinking? You said so on \($0.formatted(.dateTime.month(.wide).day()))." }
            ?? "Does it happen without thinking? Say so once you know."
        guard let day = habit.askAt, day > Date(), note.passes < 3 else { return asked }
        return asked + " Lifeform asks " + (habit.easeOn == nil ? "" : "again ") + "on " + day.formatted(.dateTime.month(.wide).day()) + "."
    }

    private var ease: Binding<Habit.Ease?> {
        Binding { habit.ease } set: { choice in
            guard let choice, choice != habit.ease else { return }
            note.moveHabit(to: choice)
            save()
        }
    }

    private func save() {
        try? context.save()
        Task { await Reminders.shared.reschedule() }
    }
}

/// Habits that just happen now.
struct YoursNow: View {
    let notes: [Note]
    /// On an area's page each opens the page it grew on.
    var opens = false

    @Environment(\.modelContext) private var context

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Yours now").eyebrow()
            VStack(spacing: 0) {
                ForEach(notes) { note in
                    ForEach(note.yours) { habit in
                        Rectangle().fill(Theme.line).frame(height: 1)
                        if opens {
                            NavigationLink(value: LifeStop.log(.note(note))) { row(habit) }.buttonStyle(.plain)
                        } else {
                            row(habit).contextMenu {
                                Button("Remove", systemImage: "trash", role: .destructive) {
                                    note.habits.removeAll { $0.id == habit.id }
                                    try? context.save()
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func row(_ habit: Habit) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(habit.words).font(.lfBodyMedium).lineSpacing(3).foregroundStyle(Theme.ink)
            if let since = habit.mineSince {
                Text("Since \(since.formatted(.dateTime.month(.wide).day()))").font(.lfCaption).foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.leading)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// Makes a habit of what made a milestone possible. It gets a page of its own,
/// so nothing on the page it came from changes.
struct HabitFromMilestoneView: View {
    let milestone: Note
    let made: (Note) -> Void

    @Environment(\.modelContext) private var context
    @State private var moment = ""
    @State private var action = ""

    var body: some View {
        EditorSheet(title: "A micro habit", canSave: !moment.trimmed.isEmpty && !action.trimmed.isEmpty) {
            let page = milestone.pageToKeepGoing(in: context)
            page.beginHabit(moment: moment.trimmed, action: action.trimmed)
            try? context.save()
            Reminders.shared.markHere()
            made(page)
        } content: {
            VStack(alignment: .leading, spacing: 24) {
                Text("Something tiny, after a moment your day already has.").font(.lfCallout).foregroundStyle(.secondary)
                Quoted(words: milestone.madePossible, note: "What made it possible")
                HabitFields(moment: $moment, action: $action)
                HabitSentence(moment: moment, action: action)
            }
        }
    }
}

/// Makes a habit from a page, or changes the one growing there.
struct HabitEditView: View {
    let note: Note

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var moment: String
    @State private var action: String

    init(note: Note) {
        self.note = note
        _moment = State(initialValue: note.habit?.moment ?? "")
        _action = State(initialValue: note.habit?.action ?? "")
    }

    var body: some View {
        EditorSheet(title: note.habit == nil ? "A micro habit" : "Change it",
                    canSave: !moment.trimmed.isEmpty && !action.trimmed.isEmpty) {
            if note.habit == nil {
                note.beginHabit(moment: moment.trimmed, action: action.trimmed)
            } else {
                note.reshapeHabit(moment: moment.trimmed, action: action.trimmed, as: .changed)
            }
            save()
        } content: {
            VStack(alignment: .leading, spacing: 24) {
                if note.habit == nil {
                    Text("Something tiny, after a moment your day already has.").font(.lfCallout).foregroundStyle(.secondary)
                    HabitHints(note: note)
                }
                HabitFields(moment: $moment, action: $action)
                HabitSentence(moment: moment, action: action)
                if note.habit != nil {
                    VStack(alignment: .leading, spacing: 8) {
                        Button("Let it go") {
                            note.letHabitGo()
                            save()
                            dismiss()
                        }
                        .buttonStyle(OutlineButtonStyle(isSmall: true))
                        Text("What you said about it stays on this page.").font(.lfCallout).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func save() {
        try? context.save()
        Reminders.shared.markHere()
    }
}
