import SwiftData
import SwiftUI

/// The season on Today, in the color of its part of life: how they want to feel, the line they carry and the
/// one tiny thing, with a place to say how it feels.
struct SeasonToday: View {
    let season: Season
    /// The page its habit grows on.
    let page: Note?
    let needsCare: () -> Void

    @Environment(\.modelContext) private var context
    /// The question that's open, if one is.
    @State private var question: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button { AppState.shared.openSeason() } label: { words }
                .buttonStyle(.plain)
                .accessibilityHint("Opens your season")
            if let page, let habit = page.habit {
                Rectangle().fill(Theme.line).frame(height: 1)
                tiny(page, habit)
            }
            if let question {
                Rectangle().fill(Theme.line).frame(height: 1)
                FeelingPrompt(season: season, question: question) { care in
                    withAnimation { self.question = nil }
                    if care { needsCare() }
                }
                .id(question)
            } else {
                Button("Say how I feel") { withAnimation { question = "How do you feel right now?" } }
                    .font(.lfCallout)
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.tealLabel)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SoftFill())
    }

    private var color: Color { season.home.map { Theme.area($0).label } ?? Theme.tealLabel }

    private var words: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    AreaDots(areas: Array(season.areas.prefix(1)))
                    Text([season.home.map { AreaStore.shared.name(of: $0) } ?? "", season.lookingOutFor.isEmpty ? "" : season.title].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.lfCallout.weight(.medium))
                        .foregroundStyle(color)
                }
                // With nothing declared yet, the season's name leads.
                Text(season.lookingOutFor.isEmpty ? season.title : season.lookingOutFor).font(.lfTitle3.weight(.bold)).lineSpacing(3)
                let under = season.mindset.isEmpty ? season.commitment : season.mindset
                if !under.isEmpty {
                    Text(under).font(.lfBody).lineSpacing(3)
                } else if season.lookingOutFor.isEmpty {
                    Text("How do you want to feel in it?").font(.lfBody).foregroundStyle(.secondary)
                }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.lfCaption).foregroundStyle(.secondary).padding(.top, 4).accessibilityHidden(true)
        }
        .foregroundStyle(Theme.ink)
        .contentShape(Rectangle())
    }

    private func tiny(_ page: Note, _ habit: Habit) -> some View {
        HStack(spacing: 14) {
            if habit.isDone() {
                Text("Done for today.").foregroundStyle(.secondary)
                Button("Undo") { tap(page, false) }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.tealLabel)
                Spacer(minLength: 0)
            } else {
                Button { AppState.shared.openPage(page) } label: {
                    Text(habit.words)
                        .lineSpacing(3)
                        .multilineTextAlignment(.leading)
                        .foregroundStyle(Theme.ink)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens its page")
                Spacer(minLength: 0)
                Button("Did it") { tap(page, true) }.buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        }
        .font(.lfCallout)
        .frame(minHeight: 40)
    }

    private func tap(_ page: Note, _ isDone: Bool) {
        withAnimation {
            page.tapped(isDone)
            question = isDone ? "How did that feel?" : nil
        }
        try? context.save()
        Reminders.shared.markHere()
    }
}

/// Before there's a season, the way into one.
struct SeasonInvite: View {
    @State private var naming = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("What season are you in?").font(.lfTitle3.weight(.bold)).lineSpacing(3)
            Text("Choose a part of your life, and name what you're working on in it for this time. Or say what's going on above, and find it from there.")
                .font(.lfCallout)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
            Button("Name this season") { naming = true }.buttonStyle(OutlineButtonStyle(isSmall: true))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SoftFill())
        .sheet(isPresented: $naming) { SeasonSetupView() }
    }
}

// MARK: - The week

/// A short look back on the week, waiting on Today. One question at a time,
/// and any of them can be passed over.
struct SeasonWeekCard: View {
    let season: Season
    /// The page its habit grows on.
    let page: Note?
    /// Called when it's over, with true for words that may mean danger.
    let done: (_ needsCare: Bool) -> Void

    private enum Step: Equatable { case little, helping, smaller, another, mindset, reword, end }

    @Environment(\.modelContext) private var context
    @State private var step = Step.little
    @State private var words = ""
    @State private var moment = ""
    @State private var action = ""
    @State private var lately: [Felt]
    @State private var dictation = Dictation()

    init(season: Season, page: Note?, done: @escaping (_ needsCare: Bool) -> Void) {
        self.season = season
        self.page = page
        self.done = done
        _lately = State(initialValue: season.feltLately())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Looking back on the week").font(.lfCallout).foregroundStyle(.secondary)
            switch step {
            case .little: little
            case .helping: helping
            case .smaller: smaller
            case .another: another
            case .mindset: mindset
            case .reword: reword
            case .end: end
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SoftFill())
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

    // MARK: Where there was a little of it

    private var little: some View {
        VStack(alignment: .leading, spacing: 18) {
            if !lately.isEmpty { Quoted(words: lately.map(\.words).joined(separator: ", "), note: "How you said it felt") }
            if season.lookingOutFor.isEmpty {
                title("What do you want to remember about how this week felt?")
            } else {
                Quoted(words: season.lookingOutFor, note: "How you want to feel")
                title("Where was there a little of that this week?")
            }
            AnswerField(text: $words, dictation: dictation, compact: true)
            StepButtons(out: "Not now") {
                season.lookBackPassedOn = Date()
                save()
                done(false)
            } main: {
                Button("Keep it") {
                    dictation.release()
                    season.feel(words, season.lookingOutFor.isEmpty ? .word : .little)
                    let care = Care.isNeeded(for: words)
                    words = ""
                    if care { finish(true) } else { go(to: afterLittle) }
                }
                .buttonStyle(InkButtonStyle(isSmall: true))
                .disabled(words.trimmed.isEmpty)
            } other: {
                Button("Nothing comes to mind") { go(to: afterLittle) }.buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        }
    }

    private var afterLittle: Step { page?.habit == nil ? afterHabit : .helping }
    private var afterHabit: Step { season.mindset.isEmpty ? .end : .mindset }

    // MARK: The habit

    private var helping: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let habit = page?.habit { Quoted(words: habit.words, note: "Your tiny habit") }
            title(season.lookingOutFor.isEmpty ? "Is this helping?" : "Is this helping you feel that?")
            VStack(spacing: 8) {
                ChoiceRow(title: "It helps. Keep it", isOn: false) { go(to: afterHabit) }
                ChoiceRow(title: "Make it smaller", detail: "So small it feels silly", isOn: false) { begin(.smaller) }
                ChoiceRow(title: "Try something else", detail: "What you said about this one stays on its page", isOn: false) { begin(.another) }
                ChoiceRow(title: "Let it rest for now", detail: "The season goes on without it", isOn: false) {
                    page?.pauseHabit()
                    save()
                    go(to: afterHabit)
                }
                ChoiceRow(title: "Not sure yet", isOn: false) { go(to: afterHabit) }
            }
        }
    }

    private func begin(_ next: Step) {
        moment = page?.habit?.moment ?? ""
        action = next == .smaller ? page?.habit?.action ?? "" : ""
        go(to: next)
    }

    private var smaller: some View {
        VStack(alignment: .leading, spacing: 18) {
            LineField(label: "What's so small you'd do it on your worst day?", prompt: "In your own words", text: $action)
            HabitSentence(moment: moment, action: action)
            habitButtons { page?.reshapeHabit(moment: moment.trimmed, action: action.trimmed, as: .smaller) }
        }
    }

    private var another: some View {
        VStack(alignment: .leading, spacing: 18) {
            if !season.lastFelt.isEmpty { Quoted(words: season.lastFelt, note: "When you last felt a bit like that") }
            HabitFields(moment: $moment, action: $action, follows: "What else could follow it, even on your worst day?")
            HabitSentence(moment: moment, action: action)
            habitButtons {
                page?.letHabitGo()
                page?.beginHabit(moment: moment.trimmed, action: action.trimmed)
            }
        }
    }

    private func habitButtons(_ keep: @escaping () -> Void) -> some View {
        StepButtons(out: "Leave it as it was") {
            go(to: afterHabit)
        } main: {
            Button("Keep it") {
                keep()
                save()
                if Care.isNeeded(for: moment + " " + action) { finish(true) } else { go(to: afterHabit) }
            }
            .buttonStyle(InkButtonStyle(isSmall: true))
            .disabled(moment.trimmed.isEmpty || action.trimmed.isEmpty)
        }
    }

    // MARK: The mindset

    private var mindset: some View {
        VStack(alignment: .leading, spacing: 18) {
            Quoted(words: season.mindset, note: "Your mindset")
            title("Does this still help on a hard day?")
            VStack(spacing: 8) {
                ChoiceRow(title: "Yes, it helps", isOn: false) { go(to: .end) }
                ChoiceRow(title: "Say it differently", detail: "The earlier words stay with your season", isOn: false) {
                    words = season.mindset
                    go(to: .reword)
                }
                ChoiceRow(title: "Not sure yet", isOn: false) { go(to: .end) }
            }
        }
    }

    private var reword: some View {
        VStack(alignment: .leading, spacing: 18) {
            title("How would you say it now?")
            AnswerField(text: $words, dictation: dictation, compact: true)
            StepButtons(out: "Leave it as it was") {
                go(to: .end)
            } main: {
                Button("Keep it") {
                    dictation.release()
                    season.say(.mindset, words)
                    if Care.isNeeded(for: words) { finish(true) } else { go(to: .end) }
                }
                .buttonStyle(InkButtonStyle(isSmall: true))
                .disabled(words.trimmed.isEmpty)
            }
        }
    }

    // MARK: Moving on

    private var end: some View {
        VStack(alignment: .leading, spacing: 18) {
            title("That's the week.")
            Text("What you said is with your season.").font(.lfBody).foregroundStyle(.secondary)
            StepButtons { Button("Done") { finish() }.buttonStyle(InkButtonStyle(isSmall: true)) }
        }
    }

    private func go(to next: Step) {
        dictation.release()
        save()
        step = next
    }

    private func finish(_ needsCare: Bool = false) {
        season.lookedBackAt = Date()
        season.lookBackPassedOn = nil
        save()
        done(needsCare)
    }

    private func save() {
        try? context.save()
        Reminders.shared.markHere()
    }
}

/// The same questions, opened from the season's page on any day.
struct SeasonWeekView: View {
    let season: Season

    @Environment(\.dismiss) private var dismiss
    @Query private var notes: [Note]
    @State private var showsCare = false

    var body: some View {
        MonthScreen {
            if showsCare {
                CareCard { dismiss() }
            } else {
                SeasonWeekCard(season: season, page: SeasonHelp.habit(of: season, in: notes)) { care in
                    if care { showsCare = true } else { dismiss() }
                }
            }
        } top: {
            HStack {
                Button("Close", systemImage: "xmark") { dismiss() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .keyboardShortcut(.cancelAction)
                Spacer()
            }
        } bottom: {
            EmptyView()
        }
    }
}
