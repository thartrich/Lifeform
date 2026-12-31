import SwiftData
import SwiftUI

/// The conversation that follows something said on Today. Every answer is
/// saved as it's sent, and it can stop at any point.
struct TalkCard: View {
    @Bindable var note: Note
    let season: Season?
    /// The page the season's habit grows on.
    let page: Note?
    let isGrowing: Bool
    let kept: (Kept) -> Void
    /// To choose where the words go instead.
    let place: (Place?) -> Void
    let edit: () -> Void
    let needsCare: () -> Void

    @Environment(\.modelContext) private var context
    @State private var dictation = Dictation()
    @State private var move = Talk.Move.open
    @State private var isMoment = false
    @State private var passed: Set<Talk.Offer> = []
    /// The offer that's open, to change before it's kept.
    @State private var opened: Talk.Offer?
    @State private var words = ""
    @State private var beginning: Beginning?
    @State private var said = ""
    @State private var area: String?

    private struct Beginning: Identifiable {
        enum Kind { case season, habit }
        let id = UUID()
        let kind: Kind
        let offer: Talk.Offer
        let words: String
    }

    private var facts: Talk.Facts { .init(season, page: page, isGrowing: isGrowing) }
    private var exchanges: [Talk.Exchange] { note.exchanges }
    /// The answer that's showing. It's kept with the note, so it's the same
    /// after a look elsewhere.
    private var reply: String { note.pickedQuestion }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            soFar
            if reply.isEmpty { thinking } else { answering }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(FieldSurface(isActive: true))
        .animation(.easeInOut(duration: 0.25), value: reply)
        .animation(.easeInOut(duration: 0.25), value: opened)
        .task(id: exchanges.count) { await respond() }
        .task { await findArea() }
        .onDisappear {
            dictation.release()
            try? context.save()
        }
        .sheet(item: $beginning) { start in
            switch start.kind {
            case .season: SeasonSetupView(declaration: start.words) { settle(start.offer, "Your season has begun.") }
            case .habit: if let season { SeasonHabitView(season: season, action: start.words) { settle(start.offer, "It's on Today now.") } }
            }
        }
    }

    private var soFar: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(note.text).font(exchanges.isEmpty ? .lfTitle3.weight(.regular) : .lfBody).lineSpacing(4).textSelection(.enabled)
            ForEach(Array(exchanges.enumerated()), id: \.offset) { _, each in
                Quoted(words: each.question, note: "Lifeform")
                Text(each.answer).font(.lfBody).lineSpacing(4).textSelection(.enabled)
            }
        }
        .foregroundStyle(reply.isEmpty ? .primary : .secondary)
    }

    private var thinking: some View {
        HStack(spacing: 8) {
            Button("Stop here") { finish() }
                .font(.lfBodyMedium)
                .buttonStyle(.borderless)
                .foregroundStyle(Theme.tealLabel)
            Spacer(minLength: 8)
            ProgressView().controlSize(.small)
            Text("Thinking about that").font(.lfCallout).foregroundStyle(.secondary)
        }
    }

    // MARK: Answering

    private var answering: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(reply)
                .font(.lfTitle3.weight(.bold))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            if !said.isEmpty { Text(said).font(.lfCallout).foregroundStyle(.secondary) }
            if let opened {
                changing(opened)
            } else {
                if let offer = Talk.offer(first: note.text, exchanges: exchanges, facts: facts, isMoment: isMoment, passed: passed) {
                    Button(offer.title) { take(offer) }.buttonStyle(OutlineButtonStyle(isSmall: true))
                }
                if move == .wrap {
                    StepButtons { Button("Done") { finish() }.buttonStyle(InkButtonStyle(isSmall: true)) } other: { more }
                } else {
                    AnswerField(text: $note.draft, dictation: dictation, compact: true).id(exchanges.count)
                    StepButtons(out: "Stop here") {
                        finish()
                    } main: {
                        Button("Send", action: send)
                            .buttonStyle(InkButtonStyle(isSmall: true))
                            .disabled(note.draft.trimmed.isEmpty)
                    } other: {
                        more
                    }
                }
            }
        }
    }

    private var more: some View {
        Menu {
            Button("Keep going with this", systemImage: Place.page.symbol) { choose(.page) }
            Button("Choose where it goes…", systemImage: "tray") { choose(nil) }
            if exchanges.isEmpty { Button("Edit what I said", systemImage: "pencil", action: edit) }
            Button("Don't keep it", systemImage: "trash", role: .destructive, action: drop)
        } label: {
            Image(systemName: "ellipsis").foregroundStyle(Theme.tealLabel).frame(width: 36, height: 36).contentShape(Rectangle())
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityLabel("More")
    }

    private func choose(_ choice: Place?) {
        keepDraft()
        place(choice)
    }

    private func respond() async {
        let count = exchanges.count
        move = Talk.move(first: note.text, exchanges: exchanges, facts: facts)
        guard reply.isEmpty else { return }
        let answer = await Placer.talk(move, first: note.text, exchanges: exchanges, facts: facts)
        // They may have stopped, or gone elsewhere, while it was thinking.
        guard !Task.isCancelled, note.modelContext != nil, exchanges.count == count, note.keptAt == nil else { return }
        if count == 0 { isMoment = answer.reply?.isMoment ?? false }
        note.pickedQuestion = answer.shown
        try? context.save()
    }

    /// Only for where it's kept, and only when their words point to it.
    private func findArea() async {
        guard note.areas.isEmpty, Placer.unavailableReason == nil else { return }
        if case .success(let guess) = await Placer.guess(note.text, places: [.note], season: nil) { area = guess.area }
    }

    /// Kept word for word before anything answers it.
    private func send() {
        let answer = note.draft.trimmed
        guard !answer.isEmpty else { return }
        dictation.release()
        said = ""
        note.said.append(Said(ask: .talk, question: reply, text: answer, move: move))
        note.draft = ""
        note.pickedQuestion = ""
        try? context.save()
        if Care.isNeeded(for: answer) { finish(care: true) }
    }

    /// Words typed and not sent aren't lost when it stops.
    private func keepDraft() {
        dictation.release()
        let left = note.draft.trimmed
        if !left.isEmpty, !reply.isEmpty { note.said.append(Said(ask: .talk, question: reply, text: left, move: move)) }
        note.draft = ""
        note.pickedQuestion = ""
        try? context.save()
    }

    private func finish(care: Bool = false) {
        let isRisky = care || Care.isNeeded(for: note.draft)
        keepDraft()
        if note.areas.isEmpty, let area { note.areas = [area] }
        note.keptAt = Date()
        try? context.save()
        Reminders.shared.markHere()
        if isRisky { return needsCare() }
        let (note, context) = (note, context)
        let names = AreaStore.shared.names(of: note.areas)
        kept(Kept(message: names.isEmpty ? "Kept in Look back." : "Kept in Look back, under \(names).", undo: {
            guard !note.isDeleted, note.modelContext != nil else { return }
            note.keptAt = nil
            try? context.save()
        }))
    }

    private func drop() {
        dictation.release()
        let (words, date, said, context) = (note.text, note.createdAt, note.said, context)
        context.delete(note)
        try? context.save()
        kept(Kept(message: "Let go.", undo: {
            let back = Note(words, createdAt: date)
            back.said = said
            context.insert(back)
            try? context.save()
        }))
    }

    // MARK: What could come of it

    private func take(_ offer: Talk.Offer) {
        dictation.release()
        said = ""
        switch offer {
        case .season(let words): beginning = Beginning(kind: .season, offer: offer, words: words)
        case .habit(let words): beginning = Beginning(kind: .habit, offer: offer, words: words)
        case .moment: choose(.milestone)
        case .declaration(let own), .mindset(let own), .feeling(let own):
            words = own
            opened = offer
        }
    }

    private func changing(_ offer: Talk.Offer) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            LineField(label: offer.title, prompt: "In your own words", text: $words)
            StepButtons(out: "Not this") {
                passed.insert(offer)
                opened = nil
            } main: {
                Button("Keep it") { keep(offer) }
                    .buttonStyle(InkButtonStyle(isSmall: true))
                    .disabled(words.trimmed.isEmpty)
            }
        }
    }

    private func keep(_ offer: Talk.Offer) {
        switch offer {
        case .declaration: season?.say(.declaration, words)
        case .mindset: season?.say(.mindset, words)
        case .feeling: season?.feel(words)
        case .season, .habit, .moment: break
        }
        try? context.save()
        Reminders.shared.markHere()
        settle(offer, "It's with your season now.")
        if Care.isNeeded(for: words) { finish(care: true) }
    }

    private func settle(_ offer: Talk.Offer, _ message: String) {
        passed.insert(offer)
        opened = nil
        said = message
    }
}

extension Talk.Facts {
    init(_ season: Season?, page: Note?, isGrowing: Bool) {
        self.isGrowing = isGrowing
        principles = (season?.principleIDs ?? []).compactMap { PrincipleStore.shared.principle(id: $0) }.map { $0.line.isEmpty ? $0.title : $0.line }
        guard let season else { return }
        hasSeason = true
        name = season.name
        declaration = season.lookingOutFor
        mindset = season.mindset
        habit = page?.habit?.words ?? ""
        lately = season.felt.filter { $0.kind == .word && !Care.isNeeded(for: $0.words) }.suffix(4).map(\.words)
        areas = season.areas.map { AreaStore.shared.name(of: $0) }
    }
}
