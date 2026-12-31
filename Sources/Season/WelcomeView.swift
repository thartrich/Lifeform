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
    @State private var introSeen = Keeping.defaults.bool(forKey: SettingsKey.introSeen)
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
                    if mode == .first { Keeping.defaults.set(true, forKey: SettingsKey.introSeen) }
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
    @State private var touring = false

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
                .safeAreaBar(edge: .bottom) { bottomBar }
                .scrollEdgeEffectStyle(.soft, for: .top)
                .scrollEdgeEffectStyle(.soft, for: .bottom)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: page)
        #if os(iOS)
        .fullScreenCover(isPresented: $touring) { TourView(ending: continues ? "Start mine" : "Done") }
        #else
        .sheet(isPresented: $touring) { TourView(ending: continues ? "Start mine" : "Done") }
        #endif
    }

    /// A look at someone else's three months before starting their own.
    private var tour: some View {
        Button("See three months with Lifeform", systemImage: "play.circle") { touring = true }
            .buttonStyle(OutlineButtonStyle(isSmall: true))
            .padding(.top, 8)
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
                tour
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
                             detail: "Close the app and go. Your season keeps how you want to feel, and one tiny habit.") {
                        Image(systemName: "leaf")
                    }
                    IntroRow(title: "Look back",
                             detail: "Say how it went and how it felt. No scores, no streaks.") {
                        Image(systemName: "book.closed")
                    }
                }
                .padding(.top, 12)
            }
        default:
            VStack(alignment: .leading, spacing: 20) {
                Text("What to do first").eyebrow()
                IntroHeadline("Start with one question.")
                VStack(alignment: .leading, spacing: 28) {
                    IntroRow(title: "Say what you'd like to be different",
                             detail: "A few words is plenty.") { Text("1") }
                    IntroRow(title: "Find what you live by",
                             detail: "A principle or two in your own words, and a season to live them in, with how you want to feel.") { Text("2") }
                    IntroRow(title: "Go at your own pace",
                             detail: "Daily, weekly, monthly or in your own time.") { Text("3") }
                }
                .padding(.top, 12)
                if continues {
                    Text("You can skip any of it and come back later.")
                        .font(.lfCallout)
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                }
                tour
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

/// The questions: your name and photo, then what you'd like to be different a
/// month from now, with a guided month if you want one. That's all for anyone
/// who says yes. Anyone else goes on to what you value, a principle you live by, the season you're
/// in, your rhythm, then how often to be notified. A person without principles picks a few words to start
/// from, or answers three short questions. The lines are always theirs.
/// Every question can be left empty and answered later.
struct WelcomeQuestions: View {
    let mode: WelcomeMode

    private enum Step: Hashable {
        case you
        /// What they'd like to be different, and whether to stay with it.
        case month(MonthOpeningStep)
        case values
        /// Words to pick from.
        case pick
        /// Finding a principle: a time it was true, what mattered, the words.
        case moment, heart, words
        /// The principles written so far.
        case principles
        case season(SeasonStep)
        case rhythm, notifications

        /// Which dot it belongs to, after the opening.
        var part: Int {
            switch self {
            case .you, .month, .values: 0
            case .pick, .moment, .heart, .words, .principles: 1
            case .season: 2
            case .rhythm, .notifications: 3
            }
        }
    }

    /// The name, then the opening of a month. Going through setup again leaves
    /// that to Settings.
    private var dots: (current: Int, total: Int) {
        guard mode != .setup else { return (step == .you ? 0 : step.part + 1, 5) }
        switch step {
        case .you: return (0, 4)
        case .month(let opening): return ((MonthOpeningStep.allCases.firstIndex(of: opening) ?? 0) + 1, 4)
        default: return (step.part, 4)
        }
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.principleStore) private var store
    @Query private var seasons: [Season]
    @AppStorage(SettingsKey.values) private var savedValues = ""
    @AppStorage(SettingsKey.rhythm) private var savedRhythm: Rhythm = .daily
    @AppStorage(SettingsKey.frequency) private var savedFrequency: Frequency = .never
    @AppStorage(SettingsKey.onboarded) private var onboarded = false

    @State private var step: Step = .you
    @State private var isFilled = false
    @State private var profile = ProfileDraft()
    @State private var values = ""
    @State private var rhythm: Rhythm = .daily
    /// nil until they choose, so it follows the rhythm they pick.
    @State private var pickedFrequency: Frequency?
    @Query private var notes: [Note]
    @State private var draft = SeasonDraft()
    /// They went past the season without beginning one.
    @State private var skippedSeason = false
    @State private var month = MonthDraft()
    @State private var showsCare = false

    @State private var picks = PrinciplePicks()
    @State private var guide = PrincipleGuide()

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
                .safeAreaBar(edge: .bottom) { bottomBar }
                .scrollEdgeEffectStyle(.soft, for: .top)
                .scrollEdgeEffectStyle(.soft, for: .bottom)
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
        profile = ProfileDraft(.shared)
        values = savedValues
        rhythm = savedRhythm
        if mode == .setup { pickedFrequency = Frequency.saved }
        if mode == .setup, let openSeason { draft = SeasonDraft(openSeason) }
    }

    @ViewBuilder
    private var content: some View {
        if showsCare { CareCard(close: later) } else { questions }
    }

    @ViewBuilder
    private var questions: some View {
        switch step {
        case .month(let opening):
            MonthOpeningPage(step: opening, draft: $month, name: profile.name, dictation: dictation)
        case .you:
            page("You", "What should Lifeform call you?",
                 detail: "Your name and a photo, if you like. They're kept with the app on this device.") {
                LineField(label: "Name", prompt: "What you like to be called", text: $profile.name)
                PhotoField(name: profile.name, photo: $profile.photo)
            }
        case .values:
            page("What matters", month.answer == .notNow ? "That's fine. What do you value, in a sentence or two?" : "What do you value, in a sentence or two?") {
                AnswerField(text: $values, dictation: dictation)
            }
        case .pick:
            page(store.all.isEmpty ? "Your first principles" : "More principles", "What do you live by?",
                 detail: "Pick what's true for you. You can say what each one means.") {
                PrinciplePicker(picks: $picks)
                Button("Help me find the words") { go(to: .moment) }
                    .buttonStyle(.outline)
            }
        case .moment:
            page("In your words", PrincipleGuide.momentQuestion,
                 detail: "Three short questions help you find the words for something you already live by.") {
                AnswerField(text: $guide.moment, dictation: dictation)
            }
        case .heart:
            page("What mattered", PrincipleGuide.heartQuestion) {
                said(guide.moment)
                AnswerField(text: $guide.heart, dictation: dictation)
            }
        case .words:
            page("Your words", PrincipleGuide.wordsQuestion) {
                said(guide.moment)
                said(guide.heart)
                PrincipleWordsFields(guide: $guide)
            }
        case .principles:
            principlesPage
        case .season(let part):
            VStack(alignment: .leading, spacing: 20) {
                Text("Your season").eyebrow()
                SeasonStepPage(step: part, draft: $draft, growing: growing?.habit, isItsHabit: isItsHabit, dictation: dictation)
            }
        case .rhythm:
            rhythmPage
        case .notifications:
            notificationsPage
        }
    }

    /// Someone trying it as a new person has nothing growing.
    private var growing: Note? { mode == .tryAsNew ? nil : Habit.growing(in: notes) }
    private var isItsHabit: Bool {
        guard mode == .setup, let openSeason else { return false }
        return SeasonHelp.habit(of: openSeason, in: notes) != nil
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
        if !answer.trimmed.isEmpty { Quoted(words: answer.trimmed, note: "You said") }
    }

    private var principlesPage: some View {
        page("Your principles", store.all.count == 1 ? "Here's one you live by." : "Here's what you live by.",
             detail: "Open one to reword it. Each practice brings some of them back to you.") {
            if !store.all.isEmpty { principleRows }
            Button("Add another") { go(to: .pick) }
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
        }
    }

    /// Their choice, or the one that goes with the rhythm.
    private var frequency: Frequency {
        if let pickedFrequency, Frequency.options(for: rhythm).contains(pickedFrequency) { return pickedFrequency }
        return .suggested(for: rhythm)
    }

    private var notificationsPage: some View {
        page("Notifications", "How often should Lifeform notify you?",
             detail: "You can change this, and the times, in Settings.") {
            VStack(spacing: 8) {
                ForEach(Frequency.options(for: rhythm)) { option in
                    ChoiceRow(title: option.title(for: rhythm), detail: option.detail(for: rhythm),
                              isOn: frequency == option) {
                        pickedFrequency = option
                    }
                }
            }
        }
    }

    private var topBar: some View {
        VStack(spacing: 6) {
            HStack {
                Button("Later", systemImage: "xmark", action: later)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                Spacer()
                ProgressDots(current: dots.current, total: dots.total)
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

    /// Whatever they said about the month from now is kept.
    private func later() {
        dictation.release()
        if mode == .first {
            MonthStore.keep(month, in: context)
            onboarded = true
        }
        dismiss()
    }

    // MARK: Moving through

    private var isFindingPrinciple: Bool { step == .moment || step == .heart || step == .words }

    private var bottomBar: some View {
        HStack(spacing: 20) {
            if step != .you, !showsCare {
                Button("Back", action: back)
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.tealLabel)
            }
            Spacer()
            if isFindingPrinciple {
                Button("Skip") { go(to: afterPrinciples) }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.tealLabel)
            }
            if step == .season(.name), draft.isEmpty {
                Button("Not now") {
                    skippedSeason = true
                    go(to: .rhythm)
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Theme.tealLabel)
            }
            if step == .month(.wish), month.words.trimmed.isEmpty {
                Button(MonthWords.unsure, action: next)
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.tealLabel)
            }
            if !showsCare {
                Button(nextTitle, action: next)
                    .buttonStyle(.ink)
                    .disabled(!canGoOn)
            }
        }
        .padding()
    }

    private var canGoOn: Bool {
        switch step {
        case .words: guide.canSave
        case .month(let opening): month.canLeave(opening)
        default: true
        }
    }

    private var isStayingAMonth: Bool {
        if case .yes = month.answer { return true }
        return false
    }

    private var nextTitle: String {
        switch step {
        case .month(.offer): isStayingAMonth ? "Begin" : "Next"
        case .pick: picks.isEmpty ? "Next" : (picks.names.count == 1 ? "Keep it" : "Keep them")
        case .words: "Keep it"
        case .notifications: mode == .setup ? "Done" : (draft.isEmpty ? "Start" : "Start the season")
        default: "Next"
        }
    }

    /// Past the principles, showing them first when there are any.
    private var afterPrinciples: Step { store.all.isEmpty ? .season(.name) : .principles }

    private func next() {
        switch step {
        case .you: go(to: mode == .setup ? .values : .month(.wish))
        case .month(let opening):
            dictation.release()
            guard !month.needsCare else {
                showsCare = true
                return
            }
            switch opening {
            case .wish: go(to: .month(.question))
            case .question: go(to: .month(.offer))
            case .offer: if isStayingAMonth { beginMonth() } else { go(to: .values) }
            }
        case .values: go(to: store.all.isEmpty ? .pick : .principles)
        case .pick:
            picks.save(to: store)
            picks = PrinciplePicks()
            go(to: afterPrinciples)
        case .moment: go(to: .heart)
        case .heart: go(to: .words)
        case .words:
            guide.save(to: store)
            guide = PrincipleGuide()
            go(to: .principles)
        case .principles: go(to: .season(.name))
        case .season(let part):
            skippedSeason = false
            go(to: part.next(hasPrinciples: !store.all.isEmpty).map(Step.season) ?? .rhythm)
        case .rhythm: go(to: .notifications)
        case .notifications: finish()
        }
    }

    private func back() {
        switch step {
        case .you: break
        case .month(.wish): go(to: .you)
        case .month(.question): go(to: .month(.wish))
        case .month(.offer): go(to: .month(.question))
        case .values: go(to: mode == .setup ? .you : .month(.offer))
        case .pick: go(to: store.all.isEmpty ? .values : .principles)
        case .moment: go(to: .pick)
        case .heart: go(to: .moment)
        case .words: go(to: .heart)
        case .principles: go(to: .values)
        case .season(let part):
            go(to: part.before(hasPrinciples: !store.all.isEmpty).map(Step.season) ?? (store.all.isEmpty ? .pick : .principles))
        case .rhythm: go(to: .season(skippedSeason ? .name : .today))
        case .notifications: go(to: .rhythm)
        }
    }

    private func go(to next: Step) {
        dictation.release()
        step = next
    }

    /// The rest of setup comes later, once there's something to say.
    private func beginMonth() {
        dictation.release()
        guard mode != .tryAsNew else {
            dismiss()
            return
        }
        ProfileStore.shared.save(profile)
        onboarded = true
        MonthStore.shared.begin(month, isFirst: true, in: context)
        dismiss()
    }

    private func finish() {
        dictation.release()
        guard mode != .tryAsNew else {
            dismiss()
            return
        }
        ProfileStore.shared.save(profile)
        if mode == .first { MonthStore.keep(month, in: context) }
        savedValues = values.trimmed
        savedRhythm = rhythm
        if mode == .setup, let openSeason {
            if !draft.isEmpty {
                draft.apply(to: openSeason)
                draft.habit.keep(for: openSeason, in: context)
                openSeason.feel(draft.feltToday)
            }
        } else if !draft.isEmpty {
            for season in seasons where season.endedAt == nil { SeasonPage.close(season, context) }
            SeasonPage.begin(draft, context)
        }
        SeasonPage.connect(context)
        savedFrequency = frequency
        onboarded = true
        dismiss()
        Task { await Reminders.shared.frequencyChanged() }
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
