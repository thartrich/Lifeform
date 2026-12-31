import SwiftData
import SwiftUI

/// The month's own longer things. The rest are the app's: Where I stand, an
/// activity, and "How did it go?" on the page.
struct MonthSittingView: View {
    let sitting: Month.Sitting
    let month: Month
    let page: Note?
    let season: Season?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        switch sitting {
        case .whichArea: MonthAreaView()
        case .turn(let area): MonthTurnView(from: month.area ?? "", to: area)
        case .principle:
            if PrincipleStore.shared.all.isEmpty {
                PrincipleSheetView(sheet: .add) { MonthStore.shared.take($0) }
            } else {
                MonthPrincipleView()
            }
        case .step: MonthStepView(month: month, page: page)
        case .season:
            if let season, !(season.commitment + season.lookingOutFor + season.mindset).trimmed.isEmpty {
                MonthSeasonView(season: season, page: page)
            } else {
                SeasonEditor(season: season)
            }
        case .activity, .tried, .done: EmptyView()
        }
    }
}

/// Which part of life the month is about, when their words didn't say.
private struct MonthAreaView: View {
    @Query private var notes: [Note]
    @State private var picked: [String] = []

    var body: some View {
        EditorSheet(title: "A part of life", canSave: !picked.isEmpty) {
            if let area = picked.first { MonthStore.shared.turn(to: area, in: notes) }
        } content: {
            VStack(alignment: .leading, spacing: 20) {
                Text("Which part of life would you like to stay with?").font(.lfTitle).lineSpacing(4)
                AreaPicker(selection: $picked, isSingle: true)
            }
        }
    }
}

/// Another part of life is further away than the one they began with.
private struct MonthTurnView: View {
    let from: String
    let to: String

    @Query private var notes: [Note]
    @State private var picked: String?

    var body: some View {
        let store = AreaStore.shared
        EditorSheet(title: "Where I stand", canSave: picked != nil) {
            if let picked { MonthStore.shared.turn(to: picked, in: notes) }
        } content: {
            VStack(alignment: .leading, spacing: 20) {
                Text("You placed \(store.name(of: to)) furthest from the life you want. Which would you like to stay with?")
                    .font(.lfTitle)
                    .lineSpacing(4)
                VStack(spacing: 8) {
                    ChoiceRow(title: store.name(of: from), detail: "Where you began", isOn: picked == from) { picked = from }
                    ChoiceRow(title: store.name(of: to), detail: "Turn the month to this", isOn: picked == to) { picked = to }
                }
            }
        }
    }
}

/// One they already live by, or a new one.
private struct MonthPrincipleView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var picked = ""
    @State private var adding: PrincipleSheet?

    var body: some View {
        EditorSheet(title: "A principle", canSave: !picked.isEmpty) {
            MonthStore.shared.take(id: picked)
        } content: {
            VStack(alignment: .leading, spacing: 20) {
                Text("Which of these goes with this month?").font(.lfTitle).lineSpacing(4)
                VStack(spacing: 8) {
                    ForEach(PrincipleStore.shared.all) { principle in
                        ChoiceRow(title: principle.title, detail: principle.line, isOn: picked == principle.id) { picked = principle.id }
                    }
                }
                Button("Find another in your own words") { adding = .add }.buttonStyle(.outline)
            }
        }
        .sheet(item: $adding) { sheet in
            PrincipleSheetView(sheet: sheet) { picked = $0.id }
        }
    }
}

/// Their first words, and one small step from them.
private struct MonthStepView: View {
    let month: Month
    let page: Note?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var notes: [Note]
    @AppStorage(SettingsKey.monthStepDraft) private var text = ""
    @State private var turn = 0
    @State private var again: AskAgain = .week
    @State private var dictation = Dictation()
    @State private var showsCare = false

    private var questions: [String] { MonthWords.questions(for: month.path).step + Ask.step.questions.dropFirst() }
    private var question: String { questions[turn % questions.count] }
    private var first: String { (page?.text ?? month.words).trimmed }
    private var quote: String? { turn % questions.count == 0 && !first.isEmpty && first.count <= 90 && month.path != .unsure ? first : nil }
    private var principle: Principle? { PrincipleStore.shared.principle(id: month.principleID) }

    var body: some View {
        MonthScreen {
            if showsCare {
                CareCard { dismiss() }
            } else {
                Text("One small step").eyebrow()
                if !first.isEmpty { Quoted(words: first, note: "You began with") }
                if let principle { Quoted(words: principle.line.isEmpty ? principle.title : principle.line, note: "What you live by") }
                questionText
                    .font(.lfTitle)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                AnswerField(text: $text, dictation: dictation)
                AskAgainPicker(selection: $again)
            }
        } top: {
            EmptyView()
        } bottom: {
            if !showsCare {
                StepButtons(out: "Stop here") {
                    dismiss()
                } main: {
                    Button("Keep this step", action: keep)
                        .buttonStyle(InkButtonStyle(isSmall: true))
                        .disabled(text.trimmed.isEmpty)
                } other: {
                    Button("A different question") { turn += 1 }.buttonStyle(OutlineButtonStyle(isSmall: true))
                }
            }
        }
        .onDisappear { dictation.release() }
    }

    private var questionText: Text {
        guard let quote else { return Text(question) }
        return Text("\(Text("“\(quote)”").foregroundStyle(Theme.tealLabel)) \(Text(question))")
    }

    private func keep() {
        dictation.release()
        let words = text.trimmed
        guard !words.isEmpty else { return }
        MonthStore.shared.keepStep(words, question: question, quote: quote, again: again, in: notes, context: context)
        text = ""
        Reminders.shared.markHere()
        if Care.isNeeded(for: words) { showsCare = true } else { dismiss() }
    }
}

/// The season they're already in. It may still be right.
private struct MonthSeasonView: View {
    let season: Season
    let page: Note?

    @Environment(\.dismiss) private var dismiss
    @State private var isChanging = false

    private var main: String { [season.commitment, season.lookingOutFor, season.mindset].first { !$0.isEmpty } ?? season.title }

    var body: some View {
        MonthScreen {
            Text(season.title).eyebrow()
            Text("“\(main)”").font(.lfTitle).lineSpacing(4)
            if !season.commitment.isEmpty, !season.lookingOutFor.isEmpty { Quoted(words: season.lookingOutFor, note: "How you want to feel") }
            if !season.smallest.isEmpty { Quoted(words: season.smallest, note: "Still counts") }
            Text(season.commitment.isEmpty ? "Is this still what this season is about?" : "Is this still what you're committed to?").font(.lfTitle3).lineSpacing(3)
        } top: {
            EmptyView()
        } bottom: {
            StepButtons(out: "Not now") {
                dismiss()
            } main: {
                Button("Yes, keep it") {
                    MonthStore.shared.change { $0.settledSeason = true }
                    dismiss()
                }
                .buttonStyle(InkButtonStyle(isSmall: true))
            } other: {
                Button("Change it") { isChanging = true }.buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        }
        // Once it's changed, there's nothing left to ask here.
        .sheet(isPresented: $isChanging, onDismiss: { if hasChanged { dismiss() } }) {
            if let page, !season.commitment.isEmpty { PromiseView(note: page, season: season) } else { SeasonEditor(season: season) }
        }
    }

    private var hasChanged: Bool {
        if let page { return !page.key.isEmpty && season.pageKey == page.key }
        return false
    }
}

extension SettingsKey {
    /// A small step that isn't kept yet.
    static let monthStepDraft = "monthStepDraft"
}

extension MonthStore {
    func take(_ principle: Principle) { take(id: principle.id) }
    func take(id: String) { change { $0.principleID = id } }
}
