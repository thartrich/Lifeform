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

    private var ask: Ask { note.nextAsk }
    private var question: String { ask.questions[turn % ask.questions.count] }
    private var said: [Said] { note.said }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            before
            Text(question)
                .font(.lfTitle3.weight(.bold))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            AnswerField(text: $note.draft, dictation: dictation, compact: true)
                .id(said.count)
            if ask.isStep { when }
            buttons
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(FieldSurface(isActive: true))
        .animation(.easeInOut(duration: 0.25), value: said.count)
        .animation(.easeInOut(duration: 0.2), value: turn)
        .onDisappear {
            dictation.release()
            try? context.save()
        }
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
                ForEach(said.dropLast()) { Quoted(words: $0.text, note: $0.question) }
            }
            if let last = said.last { Quoted(words: last.text, note: last.question) }
        }
    }

    private var when: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Ask me about it").font(.lfCallout).foregroundStyle(.secondary)
            WrapLayout(spacing: 8) {
                ForEach(AskAgain.allCases) { choice in
                    Button(choice.title) { again = choice }
                        .buttonStyle(ChipStyle(isOn: again == choice))
                        .accessibilityAddTraits(again == choice ? .isSelected : [])
                }
            }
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
        note.answer(words, to: ask, question: question, again: again)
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
                Text(note.step.isEmpty ? note.text : note.step).font(.lfTitle3).lineSpacing(3)
                if !note.step.isEmpty {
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
