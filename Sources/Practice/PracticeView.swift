import SwiftData
import SwiftUI

/// The guided practice: arrive, move through a few principles, set one
/// intention, close. About three to five minutes.
struct PracticeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @AppStorage(SettingsKey.principlesPerDay) private var principlesPerDay = 3
    @AppStorage(SettingsKey.rhythm) private var rhythm: Rhythm = .daily
    @AppStorage(SettingsKey.nextIntention) private var nextIntention = ""
    @Query(sort: \Season.startedAt, order: .reverse) private var seasons: [Season]
    @Query private var notes: [Note]

    private enum Stage: Hashable {
        case arrive
        case step(Int)
        case intention
        case close
    }

    @State private var stage: Stage = .arrive
    @State private var steps: [PracticeStep] = []
    @State private var answers: [String] = []
    @State private var intention = ""
    @State private var startedAt = Date()
    @State private var dictation = Dictation()

    private let principles = Principles.shared

    var body: some View {
        ZStack {
            Paper()
            VStack(spacing: 0) {
                ScrollView {
                    content
                        .frame(maxWidth: 560)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 32)
                        .frame(maxWidth: .infinity)
                }
                .scrollDismissesKeyboard(.interactively)
                .safeAreaBar(edge: .top) { topBar }
                .safeAreaBar(edge: .bottom) { bottomBar }
                .scrollEdgeEffectStyle(.soft, for: .top)
                .scrollEdgeEffectStyle(.soft, for: .bottom)
            }
        }
        .animation(.easeInOut(duration: 0.45), value: stage)
        .onAppear {
            steps = PrincipleStore.shared.steps(for: Date(), count: principlesPerDay)
            answers = Array(repeating: "", count: steps.count)
            startedAt = Date()
            intention = nextIntention
        }
        .onDisappear { dictation.release() }
        .tint(Theme.tealLabel)
        #if os(macOS)
        .frame(minWidth: 560, minHeight: 560)
        #endif
    }

    // MARK: Stages

    @ViewBuilder
    private var content: some View {
        switch stage {
        case .arrive:
            VStack(spacing: 28) {
                Text(Date().formatted(.dateTime.weekday(.wide).month(.wide).day()))
                    .eyebrow()
                BreathingCircle()
                    .padding(.vertical, 12)
                Text(principles.opening)
                    .font(.lfTitle3)
                    .lineSpacing(3)
                    .multilineTextAlignment(.center)
            }
            .transition(.opacity)

        case .step(let index):
            let step = steps[index]
            VStack(alignment: .leading, spacing: 20) {
                Text("\(step.principle.number) · \(step.principle.title)")
                    .eyebrow()
                Text(step.principle.line.isEmpty ? step.principle.title : step.principle.line)
                    .font(.lfTitle)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                if let note = step.principle.note {
                    Text(note)
                        .font(.lfCallout)
                        .foregroundStyle(.secondary)
                }
                Divider().padding(.vertical, 4)
                Text(step.question)
                    .font(.lfBodyMedium)
                AnswerField(text: $answers[index], dictation: dictation)
            }
            .id(index)
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .opacity))

        case .intention:
            VStack(alignment: .leading, spacing: 20) {
                Text("Intention")
                    .eyebrow()
                Text(rhythm.intentionPrompt(daily: principles.intentionPrompt))
                    .font(.lfTitle)
                    .lineSpacing(4)
                AnswerField(text: $intention, dictation: dictation)
                if !nextIntention.isEmpty && intention == nextIntention {
                    Text("You carried this here. Change it if you like.")
                        .font(.lfCaption)
                        .foregroundStyle(.secondary)
                }
                if let season = seasons.first(where: { $0.endedAt == nil }), let words = [season.mindset, season.lookingOutFor, season.commitment].first(where: { !$0.isEmpty }) {
                    VStack(alignment: .leading, spacing: 8) {
                        Rectangle().fill(Theme.line).frame(height: 1).padding(.bottom, 10)
                        Text("This season").eyebrow()
                        Text(words).font(.lfBody).lineSpacing(3)
                    }
                    .padding(.top, 8)
                }
            }
            .transition(.opacity)

        case .close:
            VStack(spacing: 28) {
                BreathingCircle()
                if !intention.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("“\(intention.trimmingCharacters(in: .whitespacesAndNewlines))”")
                        .font(.lfTitle)
                        .lineSpacing(4)
                        .multilineTextAlignment(.center)
                }
                Text(principles.closing)
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .transition(.opacity)
        }
    }

    private var topBar: some View {
        HStack {
            Button("Close", systemImage: "xmark") {
                dictation.release()
                dismiss()
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            Spacer()
            progressDots
            Spacer()
            Color.clear.frame(width: 24, height: 24)
        }
        .padding()
    }

    private var progressDots: some View {
        let current: Int = switch stage {
        case .arrive: 0
        case .step(let i): i + 1
        case .intention: steps.count + 1
        case .close: steps.count + 2
        }
        return ProgressDots(current: current, total: steps.count + 2)
    }

    private var bottomBar: some View {
        HStack {
            if canGoBack {
                Button("Back") { move(by: -1) }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.tealLabel)
            }
            Spacer()
            Button(primaryTitle) {
                if stage == .close { finish() } else { move(by: 1) }
            }
            .buttonStyle(.ink)
            .keyboardShortcut(.defaultAction)
        }
        .padding()
    }

    private var primaryTitle: String {
        switch stage {
        case .arrive: "Begin"
        case .close: "Carry it with me"
        default: "Next"
        }
    }

    private var canGoBack: Bool {
        switch stage {
        case .arrive, .close: false
        default: true
        }
    }

    private func move(by delta: Int) {
        dictation.release()
        let order: [Stage] = [.arrive] + steps.indices.map { Stage.step($0) } + [.intention, .close]
        guard let i = order.firstIndex(of: stage) else { return }
        let next = min(max(i + delta, 0), order.count - 1)
        stage = order[next]
    }

    private func finish() {
        dictation.release()
        let entryAnswers = zip(steps, answers).map { step, text in
            Answer(principleID: step.principle.id,
                   principleTitle: step.principle.title,
                   line: step.principle.line,
                   question: step.question,
                   text: text.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        let entry = Entry(date: startedAt,
                          answers: entryAnswers,
                          intention: intention.trimmingCharacters(in: .whitespacesAndNewlines),
                          durationSeconds: Int(Date().timeIntervalSince(startedAt)))
        if !entry.intention.isEmpty {
            entry.pageKey = notes.first { $0.isUnderway && $0.step == entry.intention }?.key ?? ""
        }
        context.insert(entry)
        try? context.save()
        nextIntention = ""
        Reminders.shared.markSet(intention: entry.intention)
        dismiss()
    }
}
