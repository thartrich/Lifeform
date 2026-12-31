import SwiftData
import SwiftUI

/// The opening of a guided month: what they'd like to be different, one
/// question about it, then whether to stay with it. It's part of the first
/// setup, and Settings opens it on its own.
enum MonthOpeningStep: Hashable, CaseIterable {
    case wish, question, offer
}

/// One step of the opening. Whoever shows it has the buttons.
struct MonthOpeningPage: View {
    let step: MonthOpeningStep
    @Binding var draft: MonthDraft
    /// Greeted by name in the first setup.
    var name: String?
    let dictation: Dictation

    @State private var isChangingArea = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            switch step {
            case .wish: wish
            case .question: question
            case .offer: offer
            }
        }
        .animation(.easeInOut(duration: 0.25), value: draft.answer)
        .animation(.easeInOut(duration: 0.25), value: draft.isReading)
    }

    private func title(_ words: Text) -> some View {
        words
            .font(.lfTitle)
            .lineSpacing(4)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: What they'd like

    @ViewBuilder
    private var wish: some View {
        title(Text(name.map { MonthWords.wish($0.trimmed) } ?? MonthWords.wish))
        Text(MonthWords.wishHint).font(.lfCallout).foregroundStyle(.secondary)
        AnswerField(text: $draft.words, dictation: dictation)
            .onChange(of: draft.words) { draft.wordsChanged() }
            .onAppear { Placer.prepare() }
    }

    // MARK: One question about it

    @ViewBuilder
    private var question: some View {
        if draft.isReading {
            if let quoted = draft.quoted { Quoted(words: quoted, note: "You said") }
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Finding the next question").font(.lfCallout).foregroundStyle(.secondary)
            }
            .task { await read() }
        } else {
            if let area = draft.area { areaLabel(area) }
            title(questionText)
            if draft.question == nil {
                VStack(spacing: 8) {
                    ForEach(MonthPath.allCases, id: \.self) { path in
                        ChoiceRow(title: MonthWords.questions(for: path).plainAnswer, isOn: draft.path == path) { draft.path = path }
                    }
                }
            } else {
                AnswerField(text: $draft.reply, dictation: dictation)
            }
        }
    }

    private var questionText: Text {
        let asked = draft.question ?? MonthWords.plainQuestion
        guard let lead = draft.lead else {
            return Text(draft.start == .unsure && draft.question != nil ? "\(MonthWords.unsureStart) \(asked)" : asked)
        }
        return Text("\(Text("“\(lead)”").foregroundStyle(Theme.tealLabel)) \(Text(asked))")
    }

    /// Lifeform's guess at the part of life, small and easy to change.
    @ViewBuilder
    private func areaLabel(_ area: String) -> some View {
        Button { withAnimation { isChangingArea.toggle() } } label: {
            HStack(spacing: 8) {
                AreaDot(area: area)
                Text(AreaStore.shared.name(of: area)).font(.lfCallout.weight(.medium))
            }
            .foregroundStyle(Theme.ink)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Change the part of life")
        if isChangingArea {
            AreaPicker(selection: Binding { draft.area.map { [$0] } ?? [] } set: { draft.area = $0.last }, isSingle: true)
        }
    }

    /// A few seconds at most. Then the plain question is asked.
    private func read() async {
        let words = draft.words.trimmed
        let clock = Task {
            try? await Task.sleep(for: .seconds(6))
            if !Task.isCancelled, draft.isReading { draft.take(nil, for: words) }
        }
        let reading = await Placer.begin(words)
        clock.cancel()
        guard !Task.isCancelled, draft.isReading, draft.words.trimmed == words else { return }
        draft.take(reading, for: words)
    }

    // MARK: Staying with it

    private var weeklyDetail: String {
        func day(_ key: String) -> String {
            let days = Calendar.current.weekdaySymbols
            let index = Keeping.defaults.integer(forKey: key) - 1
            return days.indices.contains(index) ? days[index] : ""
        }
        return MonthWords.weeklyDetail(begin: day(SettingsKey.setWeekday), lookBack: day(SettingsKey.lookBackWeekday))
    }

    @ViewBuilder
    private var offer: some View {
        title(Text(MonthWords.offer))
        Text(MonthWords.offerDetail).font(.lfCallout).foregroundStyle(.secondary).lineSpacing(3)
        VStack(spacing: 8) {
            ChoiceRow(title: "Yes, a little most days", detail: MonthWords.daysDetail, isOn: draft.answer == .yes(.days)) {
                draft.answer = .yes(.days)
            }
            ChoiceRow(title: "Yes, once a week", detail: weeklyDetail, isOn: draft.answer == .yes(.weekly)) {
                draft.answer = .yes(.weekly)
            }
            ChoiceRow(title: "Not now", detail: name == nil ? "What you wrote is kept" : "What you wrote is kept, and you can look around first",
                      isOn: draft.answer == .notNow) {
                draft.answer = .notNow
            }
        }
        if case .yes = draft.answer {
            Toggle("Remind me", isOn: $draft.reminds)
                .toggleStyle(.switch)
                .font(.lfBodyMedium)
                .padding(.top, 4)
            Text("You can change the times, or turn reminders off, in Settings.")
                .font(.lfCallout)
                .foregroundStyle(.secondary)
        }
    }
}

/// The opening on its own, for someone already using Lifeform.
struct MonthOpeningView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var step: MonthOpeningStep = .wish
    @State private var draft = MonthDraft()
    @State private var dictation = Dictation()
    @State private var showsCare = false

    var body: some View {
        MonthScreen {
            if showsCare {
                CareCard(close: keepAndClose)
            } else {
                MonthOpeningPage(step: step, draft: $draft, dictation: dictation)
            }
        } top: {
            HStack {
                Button("Close", systemImage: "xmark", action: keepAndClose)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                Spacer()
                ProgressDots(current: MonthOpeningStep.allCases.firstIndex(of: step) ?? 0, total: 3)
                Spacer()
                Color.clear.frame(width: 24, height: 24)
            }
        } bottom: {
            if !showsCare {
                HStack(spacing: 20) {
                    if step != .wish {
                        Button("Back") { go(to: step == .offer ? .question : .wish) }
                            .buttonStyle(.borderless)
                            .foregroundStyle(Theme.tealLabel)
                    }
                    Spacer()
                    if step == .wish, draft.words.trimmed.isEmpty {
                        Button(MonthWords.unsure, action: next)
                            .buttonStyle(.borderless)
                            .foregroundStyle(Theme.tealLabel)
                    }
                    Button(step == .offer ? (draft.answer == .notNow ? "Done" : "Begin") : "Next", action: next)
                        .buttonStyle(.ink)
                        .disabled(!draft.canLeave(step))
                }
            }
        }
        .id(step)
        .animation(.easeInOut(duration: 0.35), value: step)
        .onDisappear { dictation.release() }
    }

    private func go(to next: MonthOpeningStep) {
        dictation.release()
        step = next
    }

    private func next() {
        dictation.release()
        guard !draft.needsCare else {
            showsCare = true
            return
        }
        switch step {
        case .wish: go(to: .question)
        case .question: go(to: .offer)
        case .offer:
            if draft.answer == .notNow { return keepAndClose() }
            MonthStore.shared.begin(draft, isFirst: false, in: context)
            AppState.shared.section = .today
            dismiss()
        }
    }

    /// Whatever was written is kept.
    private func keepAndClose() {
        dictation.release()
        MonthStore.keep(draft, in: context)
        dismiss()
    }
}

extension MonthDraft {
    var needsCare: Bool { Care.isNeeded(for: words) || Care.isNeeded(for: reply) }

    /// Apple Intelligence is reading what they said.
    var isReading: Bool {
        !words.trimmed.isEmpty && readWords != words.trimmed && Placer.unavailableReason == nil
    }

    func canLeave(_ step: MonthOpeningStep) -> Bool {
        switch step {
        case .wish: true
        case .question: !isReading
        case .offer: answer != nil
        }
    }
}

/// A screen with its own bars, like the first setup.
struct MonthScreen<Content: View, Top: View, Bottom: View>: View {
    @ViewBuilder let content: Content
    @ViewBuilder let top: Top
    @ViewBuilder let bottom: Bottom

    var body: some View {
        ZStack {
            Paper()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) { content }
                    .frame(maxWidth: 560, alignment: .leading)
                    .padding(24)
                    .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaBar(edge: .top) { top.padding() }
            .safeAreaBar(edge: .bottom) { bottom.padding() }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .scrollEdgeEffectStyle(.soft, for: .bottom)
        }
        .tint(Theme.tealLabel)
        #if os(macOS)
        .frame(minWidth: 560, minHeight: 560)
        #endif
    }
}
