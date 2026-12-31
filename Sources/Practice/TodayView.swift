import SwiftData
import SwiftUI

extension SettingsKey {
    /// What's typed on Today and not sent yet.
    static let todayDraft = "todayDraft"
}

/// Home: one field for whatever is on someone's mind, and the practice right
/// under it.
struct TodayView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    #if os(macOS)
    @Environment(\.openURL) private var openURL
    #endif
    @Query(sort: \Entry.date, order: .reverse) private var entries: [Entry]
    @Query(sort: \Season.startedAt, order: .reverse) private var seasons: [Season]
    @Query(sort: \WorkbookPage.updatedAt, order: .reverse) private var pages: [WorkbookPage]
    @Query(sort: \Note.createdAt, order: .reverse) private var notes: [Note]
    @AppStorage(SettingsKey.rhythm) private var rhythm: Rhythm = .daily
    @AppStorage(SettingsKey.lookBackWeekday) private var lookBackWeekday = 1
    @AppStorage(SettingsKey.nextIntention) private var nextIntention = ""
    @AppStorage(SettingsKey.suggestionsQuietUntil) private var quietUntil = 0.0
    @AppStorage(SettingsKey.todayDraft) private var text = ""

    @Bindable private var state = AppState.shared
    @State private var place: Place?
    /// They want to choose where these words go, instead of talking about them.
    @State private var placing: PersistentIdentifier?
    /// Words sent just now, which a clear guess may take straight to their place.
    @State private var justSent: PersistentIdentifier?
    @State private var kept: Kept?
    @State private var showsCare = false
    @State private var dictation = Dictation()
    @State private var openedActivity: ActivityStart?
    @State private var changing: FormStart?
    @State private var height: CGFloat = 0
    @State private var looks = 0
    @FocusState private var isTyping: Bool
    #if os(iOS)
    @State private var showsSettings = false
    @State private var showsProfile = false
    #endif

    private struct FormStart: Identifiable {
        let id = UUID()
        let season: Season
        let note: Note
        let reason: String
    }

    private var season: Season? { seasons.first { $0.endedAt == nil } }
    /// Words that were sent and haven't been given a place.
    private var waiting: Note? { notes.first { $0.keptAt == nil } }
    /// The page a question is showing for.
    private var asking: Note? { notes.first { $0.isUnderway && $0.persistentModelID == state.asking } }
    /// The one that has waited longest since its day.
    private var ready: Note? {
        notes.filter { $0.isReady() }.min { ($0.nextDay ?? .distantFuture) < ($1.nextDay ?? .distantFuture) }
    }
    private var growing: Note? { Habit.growing(in: notes) }
    /// The same one, when it's part of the season.
    private var itsHabit: Note? { season.flatMap { SeasonHelp.habit(of: $0, in: notes) } }
    private var showsSeason: Bool { season.map { SeasonToday.has($0, itsHabit) } ?? false }
    /// A joint page whose day has come.
    private var joint: JointPage? { Together.shared.ready() }
    private var places: [Place] {
        let canChange = !(season?.commitment.trimmed ?? "").isEmpty
        return Place.allCases.filter { $0 != .form || canChange }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    greeting
                    if showsCare { CareCard { showsCare = false } }
                    if let waiting { if place != nil || placing == waiting.persistentModelID || Care.isNeeded(for: waiting.text) { card(waiting) } else { talk(waiting) } } else if let asking { questions(asking) } else { field }
                    // One thing at a time: the rest waits while a thought is open.
                    if waiting == nil, asking == nil {
                        if let season, showsSeason { SeasonToday(season: season, page: itsHabit) { showsCare = true } }
                        practice.simultaneousGesture(leave)
                        if let growing, itsHabit == nil { HabitLine(note: growing).simultaneousGesture(leave) }
                        if let season, season.isLookBackDue(on: lookBackWeekday) {
                            SeasonWeekCard(season: season, page: itsHabit) { if $0 { showsCare = true } }
                        } else if let joint, ready == nil || (Together.shared.side(of: joint)?.askAt ?? .distantFuture) < (ready?.nextDay ?? .distantFuture) {
                            JointPickUpCard(page: joint)
                        } else if let ready { pickUp(ready) } else if let month = MonthStore.shared.month { monthCard(month) } else if let suggestion { moment(suggestion).simultaneousGesture(leave) }
                    }
                }
                .frame(maxWidth: 620)
                .padding(24)
                .frame(maxWidth: .infinity, minHeight: height)
                .contentShape(Rectangle())
                .gesture(leave)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            .scrollDismissesKeyboard(.interactively)
            .scrollEdgeEffectStyle(.soft, for: .top)
            .background(Paper())
            .navigationTitle("Today")
            // Looks again at Apple Intelligence after a trip to Settings.
            .onChange(of: scenePhase) { _, phase in 
                guard phase == .active else { return }
                looks += 1
                MonthStore.shared.seen()
                forgetOldTap()
            }
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            #if os(iOS)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showsProfile = true } label: {
                        Avatar(name: ProfileStore.shared.name, photo: ProfileStore.shared.photo?.image, size: 34)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(ProfileStore.shared.isEmpty ? "Create profile" : "Profile")
                }
                .sharedBackgroundVisibility(.hidden)
                ToolbarItem(placement: .primaryAction) {
                    Button("Settings", systemImage: "gearshape") { showsSettings = true }
                }
            }
            #endif
        }
        .onAppear(perform: forgetOldTap)
        .onAppear { if let waiting, Care.isNeeded(for: waiting.text) { showsCare = true } }
        .sheet(item: $openedActivity) { ActivityView(start: $0) }
        .sheet(item: $changing) { start in
            FormChangeView(season: start.season, reason: start.reason) {
                context.delete(start.note)
                try? context.save()
                kept = Kept(message: "Your commitment has a new form.")
                place = nil
            }
        }
        #if os(iOS)
        .background { Color.clear.sheet(isPresented: $showsSettings) { SettingsView() } }
        .background { Color.clear.sheet(isPresented: $showsProfile) { ProfileSheetView() } }
        #endif
    }

    /// A click or tap anywhere outside the field lets go of it, and puts
    /// iPhone's keyboard away. What's typed stays.
    private var leave: some Gesture {
        TapGesture().onEnded { isTyping = false }
    }

    /// "Did it" was only for the day it was tapped.
    private func forgetOldTap() {
        notes.forEach { $0.forgetOldTap() }
        try? context.save()
    }

    // MARK: Greeting

    private var greeting: some View {
        let hour = Calendar.current.component(.hour, from: Date())
        let time = hour < 12 ? "morning" : (hour < 17 ? "afternoon" : "evening")
        let name = ProfileStore.shared.name
        let words = Text(name.isEmpty ? "Good \(time)" : "Good \(time), \(name)")
            .font(.lfDisplay)
            .multilineTextAlignment(.center)
        let mark = LifeformMark()
            .fill(Theme.tealLabel)
            .frame(width: 50, height: 37)
            .accessibilityHidden(true)
        #if os(macOS)
        return HStack(spacing: 14) { mark; words }
        #else
        return VStack(spacing: 10) { mark; words }
        #endif
    }

    // MARK: The field

    private var field: some View {
        VStack(spacing: 10) {
            TodayField(text: $text, place: $place, places: places, dictation: dictation, isTyping: $isTyping, send: send)
            Group {
                // Turning it off was their choice, so there's nothing to explain.
                if Assist.shared.isOn, let reason = Placer.deviceReason { off(reason) }
            }
            .id(looks)
            if MonthStore.shared.hasLeft, kept == nil {
                Text(MonthWords.left)
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let kept {
                HStack(spacing: 12) {
                    Text(kept.message).foregroundStyle(.secondary)
                    if let keepGoing = kept.keepGoing {
                        Button("Keep going with this") {
                            self.kept = nil
                            keepGoing()
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(Theme.tealLabel)
                    }
                    if let see = kept.see {
                        Button("See it") {
                            self.kept = nil
                            see()
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(Theme.tealLabel)
                    }
                    if let undo = kept.undo {
                        Button("Undo") {
                            justSent = nil
                            undo()
                            self.kept = nil
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(Theme.tealLabel)
                    }
                }
                .font(.lfCallout)
            }
        }
        .onDisappear { MonthStore.shared.hasLeft = false }
        .onChange(of: text) {
            guard !text.isEmpty else { return }
            kept = nil
            MonthStore.shared.hasLeft = false
            Placer.prepare()
        }
    }

    /// Said plainly, so a quiet field never looks broken.
    private func off(_ reason: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(reason).foregroundStyle(.secondary)
            #if os(macOS)
            if Placer.isOff, let url = URL(string: "x-apple.systempreferences:com.apple.Siri-Settings.extension") {
                Button("Open") { openURL(url) }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.tealLabel)
            }
            #endif
        }
        .font(.lfCaption)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 6)
    }

    /// Saved first, before anything else happens to it.
    private func send() {
        let words = text.trimmed
        guard !words.isEmpty else { return }
        let note = Note(words)
        context.insert(note)
        try? context.save()
        // The name it has once it's saved.
        justSent = note.persistentModelID
        showsCare = Care.isNeeded(for: words)
        // Words that may mean danger are kept, and help comes instead of a question.
        if showsCare { note.keptAt = Date(); try? context.save() }
        kept = nil
        text = ""
    }

    /// They said something, and Lifeform answers. A place picked ahead with
    /// the plus skips it.
    private func talk(_ note: Note) -> some View {
        TalkCard(note: note, season: season, page: itsHabit, isGrowing: growing != nil) { result in
            kept = result
        } place: { choice in
            place = choice
            placing = note.persistentModelID
        } edit: {
            text = note.text
            context.delete(note)
            try? context.save()
        } needsCare: {
            showsCare = true
        }
        .id(note.persistentModelID)
    }

    private func card(_ note: Note) -> some View {
        PlaceCard(note: note, season: season, place: place, places: note.said.isEmpty ? places : places.filter { [.page, .note, .milestone].contains($0) }, canSettle: justSent == note.persistentModelID) {
            place = nil
            // Words that may mean danger get help and a page, never a question.
            if Care.isNeeded(for: note.text) {
                kept = Kept(message: "It has its own page now.")
            } else {
                state.asking = note.persistentModelID
            }
        } kept: { result in
            kept = result
            place = nil
        } edit: {
            text = note.text
            context.delete(note)
            try? context.save()
        } changeForm: {
            if let season { changing = FormStart(season: season, note: note, reason: note.text) }
        } start: { activity in
            openedActivity = ActivityStart(activity: activity, firstCard: note.text) {
                context.delete(note)
                try? context.save()
                kept = Kept(message: "On a page in All activities, in Life.")
                place = nil
            }
        }
        .id(note.persistentModelID)
    }

    // MARK: Keeping going

    private func questions(_ note: Note) -> some View {
        QuestionCard(note: note, change: {
            justSent = nil
            note.stopBeingPage()
            note.keptAt = nil
            try? context.save()
            state.asking = nil
        }, done: { needsCare in
            state.asking = nil
            if needsCare { showsCare = true } else { state.openPage(note) }
        })
        .id(note.persistentModelID)
    }

    private func pickUp(_ note: Note) -> some View {
        PickUpCard(note: note) {
            kept = nil
            withAnimation { state.asking = note.persistentModelID }
        } pass: {
            withAnimation {
                note.pass()
                kept = Kept(message: note.areas.isEmpty
                            ? "It's on its page whenever you want it."
                            : "It's on \(AreaStore.shared.names(of: note.areas)) whenever you want it.")
            }
            try? context.save()
            Task { await Reminders.shared.reschedule() }
        }
    }

    // MARK: The practice

    /// The practice, or what's set in motion, with the season beside it.
    private var practice: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                practiceButton
                Spacer(minLength: 0)
                if !showsSeason { seasonLink }
            }
            if let entry = rhythm.current(in: entries) {
                if !entry.intention.isEmpty {
                    Quoted(words: entry.intention, note: entry.isClosed ? rhythm.closedTitle : "Set in motion")
                }
                Button("Practice again") { AppState.shared.sheet = .practice }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.tealLabel)
            } else if !nextIntention.isEmpty {
                Quoted(words: nextIntention, note: "Waiting for your next practice")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 6)
    }

    @ViewBuilder
    private var practiceButton: some View {
        if let entry = rhythm.current(in: entries) {
            if entry.isClosed {
                if entry.intention.isEmpty { Text(rhythm.closedTitle).font(.lfCallout).foregroundStyle(.secondary) }
            } else {
                Button(rhythm.closeTitle) { AppState.shared.sheet = .close }.buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        } else {
            Button(rhythm.practiceTitle) { AppState.shared.sheet = .practice }.buttonStyle(OutlineButtonStyle(isSmall: true))
        }
    }

    private var seasonLink: some View {
        Button { AppState.shared.openSeason() } label: {
            HStack(spacing: 10) {
                Text(season.map { $0.commitment.isEmpty ? $0.title : $0.commitment } ?? "Name this season")
                    .font(.lfCallout)
                    .lineLimit(2)
                    .multilineTextAlignment(.trailing)
                if let season { AreaDots(areas: season.areas) }
            }
            .foregroundStyle(season == nil ? Theme.tealLabel : Theme.ink)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens your season")
    }

    // MARK: The guided month

    private func monthCard(_ month: Month) -> some View {
        MonthCard(month: month, notes: notes, pages: pages, season: season) { openedActivity = $0 } ask: { note in
            kept = nil
            withAnimation { state.asking = note.persistentModelID }
        } needsCare: {
            showsCare = true
        }
    }

    // MARK: If you have a moment

    /// One activity that fits, unless they've asked for quiet.
    private var suggestion: Activity? {
        guard Date().timeIntervalSince1970 >= quietUntil else { return nil }
        return ActivitySuggestion.pick(rhythm: rhythm, entries: entries, season: season, pages: pages)
    }

    private func moment(_ activity: Activity) -> some View {
        HStack(spacing: 6) {
            Text("If you have a moment:").foregroundStyle(.secondary)
            Button(activity.title) { openedActivity = ActivityStart(activity: activity) }
                .buttonStyle(.borderless)
                .foregroundStyle(Theme.tealLabel)
            Button("Not now", systemImage: "xmark") {
                withAnimation { quietUntil = ActivitySuggestion.quietUntil(rhythm: rhythm) }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .font(.lfCaption)
            .foregroundStyle(.secondary)
            .help("Not now")
        }
        .font(.lfCallout)
        .padding(.top, 14)
    }
}
