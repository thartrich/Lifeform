import SwiftData
import SwiftUI

/// The whole month on one page: four parts, and which one they're in. No days,
/// no counts.
struct MonthView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var notes: [Note]
    @State private var isLeaving = false

    private var store: MonthStore { .shared }

    var body: some View {
        MonthScreen {
            if let month = store.month { content(month) }
        } top: {
            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(OutlineButtonStyle(isSmall: true))
                    .keyboardShortcut(.cancelAction)
            }
        } bottom: {
            EmptyView()
        }
    }

    @ViewBuilder
    private func content(_ month: Month) -> some View {
        let first = (store.page(in: notes)?.text ?? month.words).trimmed
        Text(MonthWords.name(isFirst: month.isFirst)).font(.lfDisplay)
        Text("It moves on when you do.").font(.lfCallout).foregroundStyle(.secondary)
        if !first.isEmpty { Quoted(words: first, note: "You began with") }
        VStack(alignment: .leading, spacing: 24) {
            ForEach(MonthPart.allCases, id: \.self) { row($0, month: month, first: first) }
        }
        .padding(.vertical, 12)
        Text("If you'd rather").eyebrow()
        VStack(spacing: 8) {
            if let next = month.part.next {
                choice("Go on to \(MonthWords.title(next))", "What you skip stays in the app for later") {
                    store.goOn()
                    dismiss()
                }
            } else {
                choice("Read it back and finish", "What you said, start to finish") { finish() }
            }
            if month.pace == .weekly {
                choice("A little most days", "A question a day, and reminders just in the morning") { store.setPace(.days) }
            } else {
                choice("Once a week", "Fewer reminders, and a question that lasts the week") { store.setPace(.weekly) }
            }
            choice("Leave the guide", "Everything you've written stays") { isLeaving = true }
        }
        .confirmationDialog("Leave the guide?", isPresented: $isLeaving, titleVisibility: .visible) {
            Button("Leave the guide", role: .destructive) {
                store.leave()
                dismiss()
            }
            Button("Stay", role: .cancel) {}
        } message: {
            Text("Everything you've written stays. If you begin again, it starts from the first part.")
        }
    }

    private func finish() {
        // One sheet has to leave before the next one comes.
        dismiss()
        Task {
            try? await Task.sleep(for: .seconds(0.6))
            Reminders.shared.open(.monthEnd)
        }
    }

    private func row(_ part: MonthPart, month: Month, first: String) -> some View {
        let isHere = part == month.part
        let words = first.count > 60 ? "" : first
        return HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text("\(part.rawValue + 1)")
                .font(.lfTitle3.weight(.bold))
                .foregroundStyle(isHere ? Theme.tealLabel : Theme.ink.opacity(0.45))
                .frame(width: 28, alignment: .leading)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 10) {
                    Text(MonthWords.title(part)).font(.lfTitle3)
                    if isHere { Text("You're here").font(.lfCallout.weight(.medium)).foregroundStyle(Theme.tealLabel) }
                }
                Text(MonthWords.detail(part, activity: MonthFacts.activity(for: month.area).title, words: words))
                    .font(.lfBody)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func choice(_ title: String, _ detail: String, action: @escaping () -> Void) -> some View {
        ChoiceRow(title: title, detail: detail, isOn: false, action: action)
    }
}

/// The end: their own words, read back, and how they'd like to go on.
struct MonthEndView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var notes: [Note]
    @Query(sort: \Season.startedAt, order: .reverse) private var seasons: [Season]
    @State private var words = ""
    @State private var rhythm: Rhythm?
    @State private var dictation = Dictation()
    @State private var showsCare = false

    private var store: MonthStore { .shared }
    private var season: Season? { seasons.first { $0.endedAt == nil } }

    var body: some View {
        MonthScreen {
            if showsCare { CareCard { dismiss() } } else if let month = store.month { content(month) }
        } top: {
            HStack {
                Button("Close", systemImage: "xmark") { dismiss() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .keyboardShortcut(.cancelAction)
                Spacer()
            }
        } bottom: {
            if !showsCare {
                HStack {
                    Spacer()
                    Button("Done", action: finish).buttonStyle(.ink)
                }
            }
        }
        .onDisappear { dictation.release() }
    }

    @ViewBuilder
    private func content(_ month: Month) -> some View {
        let page = store.page(in: notes)
        let first = (page?.text ?? month.words).trimmed
        let step = MonthFacts.step(page, since: month.startedAt)
        Text(MonthWords.ending).font(.lfDisplay)
        if !first.isEmpty { Quoted(words: first, note: "When you began") }
        if let principle = PrincipleStore.shared.principle(id: month.principleID) {
            Quoted(words: principle.line.isEmpty ? principle.title : principle.line, note: "What you live by")
        }
        if let step {
            Quoted(words: step.text, note: "What you tried")
            if let how = page?.said.last(where: { $0.ask == .how && $0.date >= step.date }) { Quoted(words: how.text, note: how.question) }
        }
        if let season, let words = [season.lookingOutFor, season.commitment, season.mindset].first(where: { !$0.isEmpty }) { Quoted(words: words, note: season.title) }

        Text(MonthWords.isDifferent).font(.lfTitle).lineSpacing(4).padding(.top, 16)
        AnswerField(text: $words, dictation: dictation)

        Text(MonthWords.goingOn).font(.lfTitle).lineSpacing(4).padding(.top, 16)
        VStack(spacing: 8) {
            ForEach(Rhythm.allCases) { option in
                ChoiceRow(title: option.title, detail: option.detail, isOn: rhythm == option) { rhythm = option }
            }
        }
        Text("The guide ends here. Reminders go back to how you had them before it. You can change them in Settings.")
            .font(.lfCallout)
            .foregroundStyle(.secondary)
            .lineSpacing(3)
    }

    private func finish() {
        dictation.release()
        let said = words.trimmed
        if !said.isEmpty { store.answer(said, to: MonthWords.isDifferent, quote: nil, in: notes, context: context) }
        store.end(rhythm: rhythm ?? .saved)
        if Care.isNeeded(for: said) { showsCare = true } else { dismiss() }
    }
}
