import SwiftData
import SwiftUI

extension SettingsKey {
    /// Whether the three opening pages have been seen.
    static let introSeen = "introSeen"
}

/// Why the welcome is open.
enum WelcomeMode {
    /// The first launch.
    case first
    /// Only the three opening pages, from Settings.
    case intro
    /// Everything again, with the person's own answers filled in.
    case setup
    /// Everything as a new person sees it. Nothing is saved.
    case tryAsNew
}

/// The first launch: three pages on what Lifeform is, how it works and what to
/// do first, then the questions. All of it can be opened again from Settings.
struct WelcomeView: View {
    var mode: WelcomeMode = .first

    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsKey.onboarded) private var onboarded = false

    @State private var introDone = false
    @State private var introSeen = UserDefaults.standard.bool(forKey: SettingsKey.introSeen)
    @State private var trialStore = PrincipleStore.temporary()

    private var showsIntro: Bool {
        !introDone && (mode != .first || !introSeen)
    }

    private var asksQuestions: Bool {
        switch mode {
        case .first: !onboarded
        case .intro: false
        case .setup, .tryAsNew: true
        }
    }

    var body: some View {
        Group {
            if showsIntro {
                IntroView(continues: asksQuestions) {
                    if mode == .first { UserDefaults.standard.set(true, forKey: SettingsKey.introSeen) }
                    if asksQuestions { introDone = true } else { dismiss() }
                }
            } else {
                WelcomeQuestions(mode: mode)
            }
        }
        .environment(\.principleStore, mode == .tryAsNew ? trialStore : .shared)
        .tint(Theme.tealLabel)
        .animation(.easeInOut(duration: 0.35), value: introDone)
        #if os(macOS)
        .frame(minWidth: 560, minHeight: 560)
        #endif
    }
}

/// What Lifeform is for, how it works, and what to do first.
struct IntroView: View {
    /// Whether the welcome questions come next.
    let continues: Bool
    let finish: () -> Void

    @State private var page = 0

    var body: some View {
        ZStack {
            Paper()
            VStack(spacing: 0) {
                ScrollView {
                    content
                        .frame(maxWidth: 560, alignment: .leading)
                        .padding(24)
                        .frame(maxWidth: .infinity)
                }
                .safeAreaBar(edge: .top) {
                    ProgressDots(current: page, total: 3)
                        .frame(maxWidth: .infinity)
                        .padding()
                }
                .scrollEdgeEffectStyle(.soft, for: .top)
                bottomBar
            }
        }
        .animation(.easeInOut(duration: 0.35), value: page)
    }

    @ViewBuilder
    private var content: some View {
        switch page {
        case 0:
            VStack(alignment: .leading, spacing: 20) {
                LifeformColorMark()
                    .frame(width: 120)
                    .padding(.vertical, 28)
                Text("What it's for").eyebrow()
                IntroHeadline("Live the life you mean to.")
                Text("Lifeform is where you set an intention, then act on it through your life. You decide what a life best lived looks like.")
                    .font(.lfTitle3)
                    .fontWeight(.regular)
                    .lineSpacing(5)
                    .foregroundStyle(.secondary)
            }
        case 1:
            VStack(alignment: .leading, spacing: 20) {
                Text("How it works").eyebrow()
                IntroHeadline("Set it. Live it. Look back.")
                VStack(alignment: .leading, spacing: 28) {
                    IntroRow(title: "Set one intention",
                             detail: "Choose one thing to carry today.") {
                        Image(systemName: "sunrise")
                    }
                    IntroRow(title: "Live it",
                             detail: "Close the app and go. Your season keeps the direction.") {
                        Image(systemName: "leaf")
                    }
                    IntroRow(title: "Look back",
                             detail: "Say how it went. No scores, no streaks.") {
                        Image(systemName: "book.closed")
                    }
                }
                .padding(.top, 12)
            }
        default:
            VStack(alignment: .leading, spacing: 20) {
                Text("What to do first").eyebrow()
                IntroHeadline("Start with three things.")
                VStack(alignment: .leading, spacing: 28) {
                    IntroRow(title: "Say what you live by",
                             detail: "What you value, and a principle or two in your own words.") { Text("1") }
                    IntroRow(title: "Name your season",
                             detail: "This time in your life, and one commitment for it.") { Text("2") }
                    IntroRow(title: "Choose your rhythm",
                             detail: "Daily, weekly, monthly or in your own time.") { Text("3") }
                }
                .padding(.top, 12)
                if continues {
                    Text("You can skip any of it and come back later.")
                        .font(.lfCallout)
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                }
            }
        }
    }

    private var bottomBar: some View {
        HStack {
            if page > 0 {
                Button("Back") { page -= 1 }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.tealLabel)
            } else {
                Button("Skip", action: finish)
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.tealLabel)
            }
            Spacer()
            Button(page < 2 ? "Next" : (continues ? "Begin" : "Done")) {
                if page < 2 { page += 1 } else { finish() }
            }
            .buttonStyle(.ink)
        }
        .padding()
    }
}

/// A headline on one line. On iPhone it's a step smaller than the other display
/// titles so it fits. Only the largest accessibility text sizes may wrap.
struct IntroHeadline: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    private let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            #if os(iOS)
            .font(.title.weight(.heavy))
            #else
            .font(.lfDisplay)
            #endif
            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
            .minimumScaleFactor(0.7)
    }
}

/// A symbol or number beside a short title and a line of detail.
struct IntroRow<Mark: View>: View {
    let title: String
    let detail: String
    @ViewBuilder let mark: Mark

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            mark
                .font(.lfTitle3.weight(.bold))
                .foregroundStyle(Theme.tealLabel)
                .frame(width: 28, alignment: .leading)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.lfTitle3)
                Text(detail)
                    .font(.lfBody)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The questions: what you value, a principle you live by, the season you're
/// in, then your rhythm. A person without principles is guided to their first
/// one by three short questions. Lifeform only asks; the words are theirs.
/// Every question can be left empty and answered later.
struct WelcomeQuestions: View {
    let mode: WelcomeMode

    private enum Step {
        case values
        /// Finding a principle: a time it was true, what mattered, the words.
        case moment, heart, words
        /// The principles written so far.
        case principles
        case season, rhythm

        /// Which of the four dots it belongs to.
        var part: Int {
            switch self {
            case .values: 0
            case .moment, .heart, .words, .principles: 1
            case .season: 2
            case .rhythm: 3
            }
        }
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.principleStore) private var store
    @Query private var seasons: [Season]
    @AppStorage(SettingsKey.values) private var savedValues = ""
    @AppStorage(SettingsKey.rhythm) private var savedRhythm: Rhythm = .daily
    @AppStorage(SettingsKey.reachOut) private var savedReachOut = false
    @AppStorage(SettingsKey.onboarded) private var onboarded = false

    @State private var step: Step = .values
    @State private var isFilled = false
    @State private var values = ""
    @State private var rhythm: Rhythm = .daily
    @State private var wantsReach = false
    @State private var draft = SeasonDraft()

    @State private var moment = ""
    @State private var heart = ""
    @State private var line = ""
    @State private var name = ""
    @State private var question = ""

    @State private var principleSheet: PrincipleSheet?
    @State private var dictation = Dictation()

    /// The season being lived now. Going through setup again edits it.
    private var openSeason: Season? { seasons.first { $0.endedAt == nil } }

    var body: some View {
        ZStack {
            Paper()
            VStack(spacing: 0) {
                ScrollView {
                    content
                        .frame(maxWidth: 560, alignment: .leading)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 24)
                        .frame(maxWidth: .infinity)
                }
                .id(step)
                .safeAreaBar(edge: .top) { topBar }
                .scrollEdgeEffectStyle(.soft, for: .top)
                bottomBar
            }
        }
        .tint(Theme.tealLabel)
        .animation(.easeInOut(duration: 0.35), value: step)
        .onAppear(perform: fill)
        .onDisappear { dictation.release() }
        .sheet(item: $principleSheet) { PrincipleSheetView(sheet: $0) }
        #if os(macOS)
        .frame(minWidth: 560, minHeight: 560)
        #endif
    }

    /// Starts from what the person already answered, or from nothing.
    private func fill() {
        guard !isFilled else { return }
        isFilled = true
        guard mode != .tryAsNew else { return }
        values = savedValues
        rhythm = savedRhythm
        wantsReach = savedReachOut
        if mode == .setup, let openSeason { draft = SeasonDraft(openSeason) }
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .values:
            page("What matters", "What do you value, in a sentence or two?") {
                AnswerField(text: $values, dictation: dictation)
            }
        case .moment:
            page(store.all.isEmpty ? "Your first principle" : "Another principle",
                 "When have you felt most like yourself?",
                 detail: "Three short questions help you find the words for something you already live by.") {
                AnswerField(text: $moment, dictation: dictation)
            }
        case .heart:
            page("What mattered", "What were you holding on to that you wouldn't let go of?") {
                said(moment)
                AnswerField(text: $heart, dictation: dictation)
            }
        case .words:
            page("Your words", "Can you say it in one line?") {
                said(moment)
                said(heart)
                VStack(alignment: .leading, spacing: 22) {
                    LineField(label: "The line you live by", prompt: "In your own words", text: $line)
                    LineField(label: "What would you call it?", prompt: "A few words", text: $name)
                    LineField(label: "What could it ask you on an ordinary day?", prompt: "Optional", text: $question)
                }
            }
        case .principles:
            principlesPage
        case .season:
            page("Your season", "What time of your life is this?") {
                SeasonFields(draft: $draft)
            }
        case .rhythm:
            rhythmPage
        }
    }

    private func page<Fields: View>(_ eyebrow: String, _ title: String, detail: String? = nil,
                                    @ViewBuilder fields: () -> Fields) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(eyebrow).eyebrow()
            Text(title)
                .font(.lfTitle)
                .lineSpacing(4)
            if let detail {
                Text(detail)
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
            }
            fields()
        }
    }

    /// An earlier answer, kept in view while the next one is written.
    @ViewBuilder
    private func said(_ answer: String) -> some View {
        if !answer.trimmed.isEmpty {
            HStack(spacing: 14) {
                Rectangle().fill(Theme.tealLabel).frame(width: 2)
                VStack(alignment: .leading, spacing: 4) {
                    Text("You said").font(.lfCaption).foregroundStyle(.secondary)
                    Text(answer.trimmed).font(.lfBody).lineSpacing(3)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
        }
    }

    private var principlesPage: some View {
        page("Your principles", store.all.count == 1 ? "Here's one you live by." : "Here's what you live by.",
             detail: "Open one to reword it. Each practice brings some of them back to you.") {
            if !store.all.isEmpty { principleRows }
            Button("Find another") { go(to: .moment) }
                .buttonStyle(.outline)
        }
    }

    private var principleRows: some View {
        CardGroup {
            ForEach(store.all) { principle in
                Button { principleSheet = .edit(principle) } label: {
                    HStack(spacing: 12) {
                        Text("\(principle.number)")
                            .foregroundStyle(.secondary)
                            .frame(width: 18, alignment: .leading)
                        Text(principle.title).multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                    }
                    .foregroundStyle(Theme.ink)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var rhythmPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Your rhythm").eyebrow()
            Text("How often do you want to work with this?")
                .font(.lfTitle)
                .lineSpacing(4)
            VStack(spacing: 8) {
                ForEach(Rhythm.allCases) { option in
                    ChoiceRow(title: option.title, detail: option.detail, isOn: rhythm == option) {
                        rhythm = option
                    }
                }
            }
            if rhythm != .own {
                Text("Should Lifeform reach out?")
                    .font(.lfBodyMedium)
                    .padding(.top, 12)
                VStack(spacing: 8) {
                    ChoiceRow(title: "Reach out to me", detail: "At times I choose, in my own words", isOn: wantsReach) {
                        wantsReach = true
                    }
                    ChoiceRow(title: "I'll come to it", detail: "No notifications, no badge", isOn: !wantsReach) {
                        wantsReach = false
                    }
                }
            }
        }
    }

    private var topBar: some View {
        VStack(spacing: 6) {
            HStack {
                Button("Later", systemImage: "xmark") {
                    if mode == .first { onboarded = true }
                    dismiss()
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                Spacer()
                ProgressDots(current: step.part, total: 4)
                Spacer()
                Color.clear.frame(width: 24, height: 24)
            }
            if mode == .tryAsNew {
                Text("Trying it as a new person. Nothing is saved.")
                    .font(.lfCaption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
    }

    // MARK: Moving through

    private var isFindingPrinciple: Bool { step == .moment || step == .heart || step == .words }

    private var bottomBar: some View {
        HStack(spacing: 20) {
            if step != .values {
                Button("Back", action: back)
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.tealLabel)
            }
            Spacer()
            if isFindingPrinciple {
                Button("Skip") { go(to: store.all.isEmpty ? .season : .principles) }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.tealLabel)
            }
            Button(nextTitle, action: next)
                .buttonStyle(.ink)
                .disabled(step == .words && line.trimmed.isEmpty && name.trimmed.isEmpty)
        }
        .padding()
    }

    private var nextTitle: String {
        switch step {
        case .words: "Keep it"
        case .rhythm: mode == .setup ? "Done" : (draft.isEmpty ? "Start" : "Start the season")
        default: "Next"
        }
    }

    private func next() {
        switch step {
        case .values: go(to: store.all.isEmpty ? .moment : .principles)
        case .moment: go(to: .heart)
        case .heart: go(to: .words)
        case .words:
            keepPrinciple()
            go(to: .principles)
        case .principles: go(to: .season)
        case .season: go(to: .rhythm)
        case .rhythm: finish()
        }
    }

    private func back() {
        switch step {
        case .values: break
        case .moment: go(to: store.all.isEmpty ? .values : .principles)
        case .heart: go(to: .moment)
        case .words: go(to: .heart)
        case .principles: go(to: .values)
        case .season: go(to: store.all.isEmpty ? .moment : .principles)
        case .rhythm: go(to: .season)
        }
    }

    private func go(to next: Step) {
        dictation.release()
        step = next
    }

    /// Saves the principle in the person's words. What they said on the way
    /// there is kept with it, and comes back when they practice it.
    private func keepPrinciple() {
        let title = name.trimmed.isEmpty ? line.trimmed : name.trimmed
        let origin = [moment.trimmed, heart.trimmed].filter { !$0.isEmpty }.joined(separator: "\n")
        store.save(Principle(
            id: UUID().uuidString,
            number: store.all.count + 1,
            title: title,
            line: name.trimmed.isEmpty ? "" : line.trimmed,
            note: origin.isEmpty ? nil : origin,
            questions: question.trimmed.isEmpty ? [] : [question.trimmed]))
        moment = ""
        heart = ""
        line = ""
        name = ""
        question = ""
    }

    private func finish() {
        dictation.release()
        guard mode != .tryAsNew else {
            dismiss()
            return
        }
        savedValues = values.trimmed
        savedRhythm = rhythm
        if mode == .setup, let openSeason {
            if !draft.isEmpty { draft.apply(to: openSeason) }
        } else if !draft.isEmpty {
            for season in seasons where season.endedAt == nil { season.endedAt = Date() }
            context.insert(draft.makeSeason())
        }
        try? context.save()
        savedReachOut = wantsReach && rhythm != .own
        onboarded = true
        dismiss()
        Task { await Reminders.shared.reachOutChanged() }
    }
}

struct ProgressDots: View {
    let current: Int
    let total: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<total, id: \.self) { i in
                Circle()
                    .fill(i <= current ? Theme.ink : Theme.line)
                    .frame(width: 6, height: 6)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(min(current + 1, total)) of \(total)")
    }
}
