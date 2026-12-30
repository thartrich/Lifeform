import SwiftData
import SwiftUI

extension SettingsKey {
    /// Whether the three opening pages have been seen.
    static let introSeen = "introSeen"
}

/// The first launch: three pages on what Lifeform is, how it works and what to
/// do first, then the questions. Anyone who has already answered them, or who
/// reopens the pages from Settings, sees only the pages.
struct WelcomeView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsKey.onboarded) private var onboarded = false

    @State private var showsIntro = !UserDefaults.standard.bool(forKey: SettingsKey.introSeen)

    var body: some View {
        Group {
            if showsIntro {
                IntroView(continues: !onboarded) {
                    UserDefaults.standard.set(true, forKey: SettingsKey.introSeen)
                    if onboarded { dismiss() } else { showsIntro = false }
                }
            } else {
                WelcomeQuestions()
            }
        }
        .tint(Theme.tealLabel)
        .animation(.easeInOut(duration: 0.35), value: showsIntro)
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

/// The questions: what you value, the principles you live by, the season you're
/// in, then your rhythm.
/// Every question can be left empty and answered later.
struct WelcomeQuestions: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var seasons: [Season]
    @AppStorage(SettingsKey.values) private var values = ""
    @AppStorage(SettingsKey.rhythm) private var rhythm: Rhythm = .daily
    @AppStorage(SettingsKey.reachOut) private var reachOut = false
    @AppStorage(SettingsKey.onboarded) private var onboarded = false

    @State private var page = 0
    @State private var valuesText = ""
    @State private var draft = SeasonDraft()
    @State private var principleSheet: PrincipleSheet?
    @State private var wantsReach = false
    @State private var dictation = Dictation()

    private let lastPage = 3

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
                .safeAreaBar(edge: .top) { topBar }
                .scrollEdgeEffectStyle(.soft, for: .top)
                bottomBar
            }
        }
        .tint(Theme.tealLabel)
        .animation(.easeInOut(duration: 0.35), value: page)
        .onAppear { valuesText = values }
        .onDisappear { dictation.release() }
        .sheet(item: $principleSheet) { PrincipleSheetView(sheet: $0) }
        #if os(macOS)
        .frame(minWidth: 560, minHeight: 560)
        #endif
    }

    @ViewBuilder
    private var content: some View {
        switch page {
        case 0:
            VStack(alignment: .leading, spacing: 20) {
                Text("What matters").eyebrow()
                Text("What do you value, in a sentence or two?")
                    .font(.lfTitle)
                    .lineSpacing(4)
                AnswerField(text: $valuesText, dictation: dictation)
            }
        case 1:
            principlesPage
        case 2:
            VStack(alignment: .leading, spacing: 20) {
                Text("Your season").eyebrow()
                Text("What time of your life is this?")
                    .font(.lfTitle)
                    .lineSpacing(4)
                SeasonFields(draft: $draft)
            }
        default:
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
    }

    private var principlesPage: some View {
        let principles = PrincipleStore.shared.all
        return VStack(alignment: .leading, spacing: 20) {
            Text("Your principles").eyebrow()
            Text("What do you live by?")
                .font(.lfTitle)
                .lineSpacing(4)
            Text(principles.isEmpty
                 ? "Write one or two in your own words. Each practice brings some of them back to you."
                 : "These are yours. Open one to reword it or let it go.")
                .font(.lfCallout)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
            if !principles.isEmpty {
                CardGroup {
                    ForEach(principles) { principle in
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
            Button(principles.isEmpty ? "Write a principle" : "Add a principle") { principleSheet = .add }
                .buttonStyle(.outline)
        }
    }

    private var topBar: some View {
        HStack {
            Button("Later", systemImage: "xmark") {
                onboarded = true
                dismiss()
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            Spacer()
            ProgressDots(current: page, total: lastPage + 1)
            Spacer()
            Color.clear.frame(width: 24, height: 24)
        }
        .padding()
    }

    private var bottomBar: some View {
        HStack {
            if page > 0 {
                Button("Back") { page -= 1 }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.tealLabel)
            }
            Spacer()
            Button(page == lastPage ? (draft.isEmpty ? "Start" : "Start the season") : "Next") {
                dictation.release()
                if page < lastPage { page += 1 } else { finish() }
            }
            .buttonStyle(.ink)
        }
        .padding()
    }

    private func finish() {
        values = valuesText.trimmed
        if !draft.isEmpty {
            for season in seasons where season.endedAt == nil { season.endedAt = Date() }
            context.insert(draft.makeSeason())
            try? context.save()
        }
        reachOut = wantsReach && rhythm != .own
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
