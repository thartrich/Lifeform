import SwiftData
import SwiftUI

/// One question at a time about something someone keeps going with. Each
/// follows from the last answer. It stops at a small step, after a few
/// questions, or whenever they do, and the next question waits on the page.
struct QuestionCard: View {
    @Bindable var note: Note
    /// Shown at the start, when Lifeform picked the place itself.
    var change: (() -> Void)?
    /// Called when the sitting ends, with true if they said something that may
    /// mean they're in danger.
    let done: (_ needsCare: Bool) -> Void

    @Environment(\.modelContext) private var context
    @State private var dictation = Dictation()
    @State private var again: AskAgain = .week
    /// Which wording of the question is showing.
    @State private var turn = 0
    @State private var answered = 0
    @State private var showsEarlier = false
    /// Began without a part of life, so it's offered beside the small step.
    @State private var offersArea: Bool
    /// How many answers there were when the question was last settled. Once
    /// it is, it doesn't change under someone who's writing.
    @State private var settledAt: Int?
    /// Set while it's about a habit instead.
    @State private var habit: HabitCard.Step?
    @Query private var notes: [Note]

    init(note: Note, change: (() -> Void)? = nil, done: @escaping (_ needsCare: Bool) -> Void) {
        _note = Bindable(wrappedValue: note)
        self.change = change
        self.done = done
        _offersArea = State(initialValue: note.areas.isEmpty)
        // On its day, the habit's question takes the place of the page's own.
        _habit = State(initialValue: note.habitIsDue() ? .ask : nil)
    }

    private var isChoosing: Bool { settledAt != said.count && canChoose }
    /// The first question and "How did it go?" are always the same.
    private var canChoose: Bool {
        guard ask != .want, ask != .feel, ask != .how, note.pickedQuestion.isEmpty, note.draft.isEmpty, let last = note.lastAnswer else { return false }
        return !Care.isNeeded(for: last.text) && Placer.unavailableReason == nil
    }

    private var ask: Ask { note.nextAsk }
    /// The picked one first, then the rest in order.
    private var questions: [String] {
        let all = ask == .feel ? Feeling.questions(for: note.text) : ask.questions
        guard all.contains(note.pickedQuestion) else { return all }
        return [note.pickedQuestion] + all.filter { $0 != note.pickedQuestion }
    }
    private var question: String { questions[turn % questions.count] }
    /// Their own words, before the question that follows from them.
    private var quote: String? {
        guard turn % questions.count == 0 else { return nil }
        if ask == .how { return note.step.isEmpty || note.step.count > 90 ? nil : note.step }
        return note.pickedQuote.isEmpty ? nil : note.pickedQuote
    }
    private var said: [Said] { note.said }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            if let habit {
                HabitCard(note: note, start: habit, done: done)
            } else {
                before
                if isChoosing { choosing } else { asking }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(FieldSurface(isActive: true))
        .animation(.easeInOut(duration: 0.25), value: said.count)
        .animation(.easeInOut(duration: 0.2), value: turn)
        .task(id: said.count) { await choose() }
        .onDisappear {
            dictation.release()
            try? context.save()
        }
    }

    private var choosing: some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            Text("Finding the next question").font(.lfCallout).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Button("Stop here") { finish() }
                .font(.lfCallout)
                .buttonStyle(.borderless)
                .foregroundStyle(Theme.tealLabel)
        }
    }

    /// A few seconds at most. Then the first in the list is asked.
    private func choose() async {
        guard habit == nil, isChoosing, let last = note.lastAnswer else {
            settledAt = said.count
            return
        }
        let count = said.count
        let clock = Task {
            try? await Task.sleep(for: .seconds(6))
            if !Task.isCancelled, note.said.count == count { settledAt = count }
        }
        let next = await Placer.next(about: note.text, answer: last.text, questions: ask.questions)
        clock.cancel()
        guard !Task.isCancelled, settledAt != count, note.said.count == count else { return }
        if let next {
            note.pickedQuestion = ask.questions[next.index]
            note.pickedQuote = next.quote ?? ""
        }
        settledAt = count
    }

    private var asking: some View {
        VStack(alignment: .leading, spacing: 18) {
            questionText
                .font(.lfTitle3.weight(.bold))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            AnswerField(text: $note.draft, dictation: dictation, compact: true)
                .id(said.count)
            if ask.isStep {
                AskAgainPicker(selection: $again)
                if offersArea {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Which part of life is this? Leave it open if you like.").font(.lfCallout).foregroundStyle(.secondary)
                        AreaPicker(selection: $note.areas)
                    }
                }
            }
            buttons
            if canBecomeHabit { offer }
        }
    }

    /// Beside "How did it go?", for a step they tried. One grows at a time.
    private var canBecomeHabit: Bool {
        ask == .how && !note.step.isEmpty && note.habit == nil && Habit.growing(in: notes) == nil
    }

    private var offer: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Would you like this to become a habit?").font(.lfBodyMedium)
                Text("It would be something tiny you do after a moment your day already has.")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
            }
            Button("Make it a habit", action: makeHabit).buttonStyle(OutlineButtonStyle(isSmall: true))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SoftFill())
    }

    /// What they've written about how it went is kept first.
    private func makeHabit() {
        dictation.release()
        let words = note.draft.trimmed
        if words.isEmpty || Ask.isUnsure(words) {
            note.draft = ""
        } else {
            note.answer(words, to: ask, question: question, quote: quote, again: again)
            answered += 1
            Reminders.shared.markHere()
        }
        try? context.save()
        if Care.isNeeded(for: words) { finish(needsCare: true) } else { withAnimation { habit = .make } }
    }

    private var questionText: Text {
        guard let quote else { return Text(question) }
        return Text("\(Text("“\(quote)”").foregroundStyle(Theme.tealLabel)) \(Text(question))")
    }

    private var header: some View {
        HStack(spacing: 8) {
            AreaDots(areas: note.areas)
            Text(note.areas.isEmpty ? Place.page.title : AreaStore.shared.names(of: note.areas))
                .font(.lfCallout.weight(.medium))
            Spacer(minLength: 8)
            if let change, said.isEmpty {
                Button("Change", action: change)
                    .font(.lfCallout)
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.tealLabel)
                    .accessibilityHint("Choose another place for these words")
            }
        }
    }

    /// Their first words and the last thing they said, with the rest a tap away.
    private var before: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("“\(note.text)”").font(said.isEmpty ? .lfTitle3 : .lfCallout).lineSpacing(3)
                .foregroundStyle(said.isEmpty ? .primary : .secondary)
            if said.count > 1 {
                Button(showsEarlier ? "Hide earlier answers" : "Earlier answers") {
                    withAnimation { showsEarlier.toggle() }
                }
                .font(.lfCaption)
                .buttonStyle(.borderless)
                .foregroundStyle(Theme.tealLabel)
            }
            if showsEarlier {
                ForEach(said.dropLast()) { Quoted(words: $0.text, note: $0.asked) }
            }
            if let last = said.last { Quoted(words: last.text, note: last.asked) }
        }
    }

    private var buttons: some View {
        WrapLayout(spacing: 10) {
            Button(ask.isStep ? "Keep this step" : "Next", action: next)
                .buttonStyle(InkButtonStyle(isSmall: true))
            Button("A different question") { turn += 1 }
                .buttonStyle(OutlineButtonStyle(isSmall: true))
            Button(said.isEmpty ? "Not now" : "Stop here") { finish() }
                .buttonStyle(OutlineButtonStyle(isSmall: true))
        }
    }

    /// Nothing written, or "I don't know", is a fine place to stop.
    private func next() {
        dictation.release()
        let words = note.draft.trimmed
        guard !words.isEmpty, !Ask.isUnsure(words) else {
            note.draft = ""
            finish()
            return
        }
        let wasStep = ask.isStep
        note.answer(words, to: ask, question: question, quote: quote, again: again)
        try? context.save()
        Reminders.shared.markHere()
        answered += 1
        turn = 0
        let needsCare = Care.isNeeded(for: words)
        if wasStep || needsCare || answered >= Ask.sitting { finish(needsCare: needsCare) }
    }

    private func finish(needsCare: Bool = false) {
        dictation.release()
        // Opened and left as it was, so it isn't offered again until tomorrow.
        if answered == 0, note.isReady() { note.pass() }
        try? context.save()
        done(needsCare)
    }
}

/// When Today brings a step back.
struct AskAgainPicker: View {
    @Binding var selection: AskAgain
    var title = "Ask me about it"

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.lfCallout).foregroundStyle(.secondary)
            WrapLayout(spacing: 8) {
                ForEach(AskAgain.allCases) { choice in
                    Button(choice.title) { selection = choice }
                        .buttonStyle(ChipStyle(isOn: selection == choice))
                        .accessibilityAddTraits(selection == choice ? .isSelected : [])
                }
            }
        }
    }
}

/// A page on Today, on the day they asked to be asked.
struct PickUpCard: View {
    let note: Note
    let pickUp: () -> Void
    let pass: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                AreaDots(areas: note.areas)
                Text("Pick it up again").font(.lfCallout).foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(note.habitIsDue() ? Habit.question : (note.step.isEmpty ? note.text : note.step)).font(.lfTitle3).lineSpacing(3)
                if !note.habitIsDue(), let plan = note.plan, note.lastAnswer?.ask.isStep == true {
                    Text("\(plan.place), \(plan.when.formatted(.dateTime.weekday(.wide).month(.wide).day()))")
                        .font(.lfCallout)
                        .foregroundStyle(.secondary)
                }
                if note.habitIsDue(), let habit = note.habit {
                    Text(habit.words).font(.lfCallout).foregroundStyle(.secondary)
                } else if !note.step.isEmpty, note.step != note.text {
                    Text("From “\(note.text)”").font(.lfCallout).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            HStack(spacing: 10) {
                Button("Pick it up", action: pickUp).buttonStyle(OutlineButtonStyle(isSmall: true))
                Button("Not today", action: pass)
                    .buttonStyle(.borderless)
                    .font(.lfCallout)
                    .foregroundStyle(Theme.tealLabel)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SoftFill())
    }
}
