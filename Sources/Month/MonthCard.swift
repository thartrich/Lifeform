import SwiftData
import SwiftUI

extension SettingsKey {
    /// An answer on the month's card that isn't kept yet.
    static let monthDraft = "monthDraft"
}

/// The guided month on Today: one question to carry, and one longer thing to
/// do when there's time. Never a list.
struct MonthCard: View {
    let month: Month
    let notes: [Note]
    let pages: [WorkbookPage]
    let season: Season?
    let open: (ActivityStart) -> Void
    /// The month's page, to say how its step went.
    let ask: (Note) -> Void
    /// Called when they said something that may mean they're in danger.
    let needsCare: () -> Void

    @Environment(\.modelContext) private var context
    @AppStorage(SettingsKey.monthDraft) private var text = ""
    @State private var isWriting = false
    @State private var dictation = Dictation()
    @State private var sitting: OpenSitting?

    private struct OpenSitting: Identifiable {
        let sitting: Month.Sitting
        let id = UUID()
    }

    private var store: MonthStore { .shared }
    private var page: Note? { store.page(in: notes) }
    private var facts: Month.Facts { MonthFacts.find(for: month, page: page, pages: pages, season: season) }
    private var question: String? { month.question(on: Date(), hasTried: facts.hasTried) }
    private var isWeekly: Bool { month.pace == .weekly }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            if month.hasBeenAway(Date()) { welcomeBack } else { today }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SoftFill())
        .animation(.easeInOut(duration: 0.25), value: month)
        .animation(.easeInOut(duration: 0.25), value: isWriting)
        .onAppear {
            store.seen()
            isWriting = !text.isEmpty
        }
        .onDisappear { dictation.release() }
        .sheet(item: $sitting) { MonthSittingView(sitting: $0.sitting, month: month, page: page, season: season) }
    }

    private var header: some View {
        HStack(spacing: 8) {
            if let area = month.area { AreaDot(area: area) }
            Text("\(MonthWords.title(month.part)) · \(MonthWords.name(isFirst: month.isFirst))")
                .font(.lfCallout.weight(.medium))
            Spacer(minLength: 8)
            Button("See it all") { AppState.shared.sheet = .month }
                .font(.lfCallout)
                .buttonStyle(.borderless)
                .foregroundStyle(Theme.tealLabel)
        }
    }

    // MARK: Today

    @ViewBuilder
    private var today: some View {
        if month.isResting(Date()) {
            Text("That's on its page.").font(.lfTitle3).lineSpacing(3)
            Text(question == nil ? "There are no more questions in this part." : "There's another \(isWeekly ? "next week" : "tomorrow").")
                .font(.lfCallout)
                .foregroundStyle(.secondary)
            WrapLayout(spacing: 10) {
                sittingButton
                if question != nil {
                    Button("Ask me now") { store.anotherQuestion(skips: false) }.buttonStyle(OutlineButtonStyle(isSmall: true))
                }
            }
        } else if let question {
            VStack(alignment: .leading, spacing: 6) {
                Text(isWeekly ? "Something to carry this week" : "Something to carry today").font(.lfCaption).foregroundStyle(.secondary)
                questionText(question)
                    .font(.lfTitle3)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if isWriting { writing(question) } else { carrying }
        } else {
            Text(isDone ? "That's \(MonthWords.title(month.part)), whenever you're ready to go on." : "One thing left here, when you have fifteen minutes.")
                .font(.lfTitle3)
                .lineSpacing(3)
            WrapLayout(spacing: 10) { sittingButton }
        }
    }

    private func questionText(_ question: String) -> Text {
        guard let quote = month.quote(for: question) else { return Text(question) }
        return Text("\(Text("“\(quote)”").foregroundStyle(Theme.tealLabel)) \(Text(question))")
    }

    @ViewBuilder
    private var carrying: some View {
        WrapLayout(spacing: 10) {
            Button("Write something") { isWriting = true }.buttonStyle(OutlineButtonStyle(isSmall: true))
            Button("Another question") { store.anotherQuestion() }.buttonStyle(OutlineButtonStyle(isSmall: true))
            sittingButton
        }
        Text(isDone ? MonthWords.onlyThink : "\(MonthWords.onlyThink) When you have fifteen minutes, there's one thing to do.")
            .font(.lfCallout)
            .foregroundStyle(.secondary)
            .lineSpacing(3)
    }

    @ViewBuilder
    private func writing(_ question: String) -> some View {
        AnswerField(text: $text, dictation: dictation, compact: true)
        WrapLayout(spacing: 10) {
            Button("Keep it") { keep(question) }
                .buttonStyle(InkButtonStyle(isSmall: true))
                .disabled(text.trimmed.isEmpty)
            Button("Not now") {
                dictation.release()
                text = ""
                isWriting = false
            }
            .buttonStyle(OutlineButtonStyle(isSmall: true))
        }
    }

    private func keep(_ question: String) {
        dictation.release()
        let words = text.trimmed
        guard !words.isEmpty else { return }
        store.answer(words, to: question, quote: month.quote(for: question), in: notes, context: context)
        text = ""
        isWriting = false
        Reminders.shared.markHere()
        if Care.isNeeded(for: words) { needsCare() }
    }

    // MARK: The longer thing

    private var isDone: Bool { month.sitting(facts) == .done }

    private var sittingButton: some View {
        Button(sittingTitle, action: sit).buttonStyle(OutlineButtonStyle(isSmall: true))
    }

    private var activity: Activity { month.part == .notice ? .whereIStand : MonthFacts.activity(for: month.area) }

    private var sittingTitle: String {
        switch month.sitting(facts) {
        case .activity: activity.title
        case .whichArea: "Choose a part of life"
        case .turn: "Choose where to stay"
        case .principle: "Find a principle"
        case .step: "Choose one small step"
        case .tried: "How did it go?"
        case .season: season == nil ? "Name a season" : "Look at your season"
        case .done: month.part.next.map { "Go on to \(MonthWords.title($0))" } ?? "Read it back"
        }
    }

    private func sit() {
        let next = month.sitting(facts)
        switch next {
        case .activity:
            // One they began and left is picked up where it was.
            let begun = pages.first { $0.activityRaw == activity.id && $0.keptAt == nil && $0.startedAt >= month.startedAt }
            open(ActivityStart(activity: activity, page: begun))
        case .tried:
            if let page {
                if !page.isUnderway { page.keepGoing() }
                ask(page)
            }
        case .done:
            if month.part.next == nil { AppState.shared.sheet = .monthEnd } else { store.goOn() }
        case .whichArea, .turn, .principle, .step, .season:
            sitting = OpenSitting(sitting: next)
        }
    }

    // MARK: After time away

    @ViewBuilder
    private var welcomeBack: some View {
        Text("Good to see you. You were partway through \(MonthWords.title(month.part)).").font(.lfTitle3).lineSpacing(3)
        WrapLayout(spacing: 10) {
            Button("Pick it up") {
                store.change { _ in }
                Reminders.shared.markHere()
            }
            .buttonStyle(InkButtonStyle(isSmall: true))
            if let next = month.part.next {
                Button("Go on to \(MonthWords.title(next))") { store.goOn() }.buttonStyle(OutlineButtonStyle(isSmall: true))
            }
            Button("Leave the guide") { store.leave() }.buttonStyle(OutlineButtonStyle(isSmall: true))
        }
    }
}
