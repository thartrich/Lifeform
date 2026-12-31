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
    @State private var passed: Set<Talk.Offer> = []
    /// The offer that's open, to change before it's kept.
    @State private var opened: Talk.Offer?
    @State private var words = ""
    @State private var beginning: Beginning?
    @State private var said = ""
    @State private var area: String?
    /// They said this is their season now, so the open one rests or closes.
    @State private var isChanging = false
    @State private var closing: Season?
    @State private var last: Season?

    private struct Beginning: Identifiable {
        enum Kind { case season, habit }
        let id = UUID()
        let kind: Kind
        let offer: Talk.Offer
        let words: String
        var name = ""
    }

    private var facts: Talk.Facts {
        var facts = Talk.Facts(season, page: page, isGrowing: isGrowing)
        facts.topic = about.map { AreaStore.shared.name(of: $0) } ?? ""
        return facts
    }
    /// The part of life they named, or the one their words point to.
    private var about: String? {
        exchanges.last { $0.move == .about }.flatMap { AreaStore.shared.area(named: $0.answer) } ?? area
    }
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
        .task(id: exchanges.count) { await findArea() }
        .onDisappear {
            dictation.release()
            try? context.save()
        }
        .sheet(item: $closing, onDismiss: {
            // Only once it's closed. Leaving the look back changes nothing.
            if isChanging, let last, !last.isOpen { beginThis() }
        }) { SeasonCloseView(season: $0) }
        .sheet(item: $beginning) { start in
            switch start.kind {
            case .season: SeasonSetupView(name: start.name, area: about, declaration: start.words) { settle(start.offer, "Your season has begun.") }
            case .habit: if let season { SeasonHabitView(season: season, action: start.words) { settle(start.offer, "It's on Today now.") } }
            }
        }
    }

    /// Begins the season they've said this is, with their own words in it.
    private func beginThis() {
        let want = exchanges.last { $0.move == .wantFeel }.map(\.answer) ?? ""
        let words = Ask.isUnsure(want) || Feeling.saysHard(want) ? "" : want
        isChanging = false
        beginning = Beginning(kind: .season, offer: .season(name: "", declaration: words), words: words)
    }

    /// Something bigger came up. The open season keeps everything either way.
    private func change(from season: Season) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Rectangle().fill(Theme.line).frame(height: 1)
            if isChanging {
                Text("“\(season.title)” can rest while this one takes its turn. It keeps everything, and you pick it up where you left off. Or look back on it and close it first.")
                    .font(.lfCallout)
                    .lineSpacing(3)
                WrapLayout(spacing: 10) {
                    Button("Let it rest", action: beginThis).buttonStyle(OutlineButtonStyle(isSmall: true))
                    Button("Close it first…") { last = season; closing = season }.buttonStyle(OutlineButtonStyle(isSmall: true))
                }
            } else {
                HStack(spacing: 12) {
                    Text("Is this your season now?").font(.lfCallout).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    Button("Yes, it is") { isChanging = true }.buttonStyle(OutlineButtonStyle(isSmall: true))
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: isChanging)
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
            Button("Just keep this") { finish() }
                .font(.lfBodyMedium)
                .buttonStyle(.borderless)
                .foregroundStyle(Theme.tealLabel)
            Spacer(minLength: 8)
            ProgressView().controlSize(.small)
            Text("Thinking about that").font(.lfCallout).foregroundStyle(.secondary)
        }
    }

    // MARK: Answering

    private var offer: Talk.Offer? {
        Talk.offer(first: note.text, exchanges: exchanges, facts: facts, passed: passed)
    }

    private var answering: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let path = Talk.path(move, first: note.text, exchanges: exchanges, facts: facts) { way(path.steps, path.at) }
            Text(reply)
                .font(.lfTitle3.weight(.bold))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            if move == .someone { company }
            if !said.isEmpty { Text(said).font(.lfCallout).foregroundStyle(.secondary) }
            if let opened {
                changing(opened)
            } else if move == .wrap {
                ending
            } else {
                if move == .about {
                    WrapLayout(spacing: 8) {
                        ForEach(AreaStore.shared.all, id: \.self) { part in
                            let name = AreaStore.shared.name(of: part)
                            Button(name) { note.draft = note.draft == name ? "" : name }
                                .buttonStyle(ChipStyle(isOn: note.draft == name, color: Theme.area(part)))
                        }
                    }
                }
                AnswerField(text: $note.draft, dictation: dictation, compact: true).id(exchanges.count)
                StepButtons(out: "Just keep this") {
                    finish()
                } main: {
                    Button("Send", action: send)
                        .buttonStyle(InkButtonStyle(isSmall: true))
                        .disabled(note.draft.trimmed.isEmpty)
                } other: {
                    more
                }
                if let offer {
                    Rectangle().fill(Theme.line).frame(height: 1)
                    HStack(spacing: 12) {
                        Text("If you're ready").font(.lfCallout).foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                        Button(offer.title) { take(offer) }.buttonStyle(OutlineButtonStyle(isSmall: true))
                    }
                }
            }
        }
    }

    /// Where this is going, so it never feels like questions without an end.
    private func way(_ steps: [String], _ at: Int) -> some View {
        WrapLayout(spacing: 8) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(spacing: 8) {
                    Text(step)
                        .fontWeight(index == at ? .semibold : .regular)
                        .foregroundStyle(index == at ? Theme.tealLabel : Color.secondary)
                    if index < steps.count - 1 { Image(systemName: "chevron.right").foregroundStyle(.secondary) }
                }
            }
        }
        .font(.lfCaption)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(at + 1) of \(steps.count), \(steps[at])")
    }

    /// Quiet, and only there if they want it.
    @ViewBuilder
    private var company: some View {
        if let url = URL(string: "https://findahelpline.com") {
            HStack(spacing: 6) {
                Text("Or talk to someone now, free and private.").foregroundStyle(.secondary)
                Link("Find a Helpline", destination: url).foregroundStyle(Theme.tealLabel)
            }
            .font(.lfCallout)
        }
    }

    /// What they said that matters most, and the next step if they want it.
    private var ending: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let want = exchanges.last(where: { $0.move == .wantFeel }), !Ask.isUnsure(want.answer) {
                Quoted(words: want.answer, note: "How you'd like to feel")
            }
            if let months = exchanges.last(where: { $0.move == .months }), !Ask.isUnsure(months.answer) {
                Quoted(words: months.answer, note: "The next few months")
            }
            if let tiny = exchanges.last(where: { $0.move == .tiny }), !Ask.isUnsure(tiny.answer) {
                Quoted(words: tiny.answer, note: "One tiny thing")
            }
            StepButtons(out: offer == nil ? "" : "Just keep this") {
                finish()
            } main: {
                if let offer {
                    Button(offer.title) { take(offer) }.buttonStyle(InkButtonStyle(isSmall: true))
                } else {
                    Button("Done") { finish() }.buttonStyle(InkButtonStyle(isSmall: true))
                }
            } other: {
                more
            }
            if let season, Talk.couldBeSeason(first: note.text, exchanges: exchanges, facts: facts) { change(from: season) }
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
        note.pickedQuestion = answer.shown
        try? context.save()
    }

    /// Only for where it's kept, and only when their words point to it.
    private func findArea() async {
        guard about == nil else { return }
        guard Placer.unavailableReason == nil, !Care.isNeeded(for: note.text) else { return }
        let words = ([note.text] + exchanges.map(\.answer)).joined(separator: ". ")
        guard !Feeling.pointsNowhere(words) else { return }
        if case .success(let guess) = await Placer.guess(words, places: [.note], season: nil), area == nil { area = guess.area }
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
        if note.areas.isEmpty, let about { note.areas = [about] }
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
        case .season(let name, let declaration): beginning = Beginning(kind: .season, offer: offer, words: declaration, name: name)
        case .habit(let words): beginning = Beginning(kind: .habit, offer: offer, words: words)
        case .page: choose(.page)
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
        case .season, .habit, .page, .moment: break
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
