import SwiftData
import SwiftUI

/// The commitment and its page are one thing. A season remembers its page, so
/// what's asked, the small steps and the promise all stay together.
enum SeasonPage {
    static func page(of season: Season, in notes: [Note]) -> Note? {
        season.pageKey.isEmpty ? nil : notes.first { $0.isPage && $0.key == season.pageKey }
    }

    /// Gives the open season's commitment a page when it has none, such as one
    /// made before there were pages. Call it when the app opens and whenever a
    /// season is saved.
    @MainActor
    static func connect(_ context: ModelContext) {
        let notes = (try? context.fetch(FetchDescriptor<Note>())) ?? []
        for note in notes where note.isPage && note.key.isEmpty { note.key = UUID().uuidString }
        // Seasons from before milestones ahead have no key yet.
        for season in (try? context.fetch(FetchDescriptor<Season>())) ?? [] where season.key.isEmpty { season.key = UUID().uuidString }
        let newestFirst = FetchDescriptor<Season>(sortBy: [SortDescriptor(\.startedAt, order: .reverse)])
        if let season = try? context.fetch(newestFirst).first(where: { $0.isOpen }), !season.commitment.trimmed.isEmpty {
            if let page = page(of: season, in: notes) {
                if page.isFromSeason {
                    page.areas = season.areas
                    // Once something has been said, the first words stay as they were.
                    if page.said.isEmpty { page.text = season.commitment }
                }
            } else {
                let page = Note(season.commitment, createdAt: season.startedAt)
                page.isFromSeason = true
                page.keepGoing()
                page.pageSince = season.startedAt
                page.areas = season.areas
                context.insert(page)
                season.pageKey = page.key
                season.pageFrom = season.startedAt
            }
        }
        try? context.save()
    }

    /// Begins a season, with its habit and how they feel today.
    @MainActor
    static func begin(_ draft: SeasonDraft, _ context: ModelContext) {
        // One at a time, so one that's still open rests. Its habit pauses too,
        // unless they've said what to do about it.
        for other in (try? context.fetch(FetchDescriptor<Season>())) ?? [] where other.isOpen {
            rest(other, context, pausingHabit: draft.habit.plan == nil)
        }
        let season = draft.makeSeason()
        context.insert(season)
        draft.habit.keep(for: season, in: context)
        season.feel(draft.feltToday)
        connect(context)
    }

    /// Sets a season aside, as it is, so another can begin. Its habit waits on
    /// its page.
    @MainActor
    static func rest(_ season: Season, _ context: ModelContext, pausingHabit: Bool = true) {
        let notes = (try? context.fetch(FetchDescriptor<Note>())) ?? []
        if pausingHabit { SeasonHelp.habit(of: season, in: notes)?.pauseHabit() }
        season.restingSince = Date()
        try? context.save()
    }

    /// Back where it was. One that's open rests in its place.
    @MainActor
    static func pickUp(_ season: Season, _ context: ModelContext) {
        for other in (try? context.fetch(FetchDescriptor<Season>())) ?? [] where other.isOpen { rest(other, context) }
        let rested = season.restingSince ?? .distantFuture
        season.restingSince = nil
        season.lookedBackAt = Date()
        let notes = (try? context.fetch(FetchDescriptor<Note>())) ?? []
        // Only the habit that was paused with it, and only when none is growing.
        if Habit.growing(in: notes) == nil,
           let page = notes.first(where: { $0.isUnderway && ($0.helps(season) || $0.key == season.pageKey) && ($0.habit?.pausedAt).map { $0 >= rested.addingTimeInterval(-60) } == true }) {
            page.resumeHabit()
        }
        connect(context)
    }

    /// The promise ends with its season. A page that was only the promise ends
    /// with it, and one with more on it stays under way.
    @MainActor
    static func close(_ season: Season, _ context: ModelContext) {
        season.endedAt = Date()
        let notes = (try? context.fetch(FetchDescriptor<Note>())) ?? []
        if let page = page(of: season, in: notes), page.isFromSeason, page.said.isEmpty {
            page.finishedAt = Date()
            page.askAt = nil
        }
        try? context.save()
    }
}

extension SeasonDraft {
    /// Filled in from what's already been said on a page. Everything can be
    /// changed before it's saved.
    init(_ page: Note, season: Season?) {
        self = season.map { SeasonDraft($0) } ?? SeasonDraft()
        func last(_ ask: Ask) -> String { page.said.last { $0.ask == ask }?.text ?? "" }
        commitment = page.step.isEmpty ? page.text : page.step
        motive = last(.behind).isEmpty ? last(.want) : last(.behind)
        smallest = ""
        areas = page.areas
    }
}

/// Makes a page the season's commitment, in the person's own words.
struct PromiseView: View {
    let note: Note
    let season: Season?

    @Environment(\.modelContext) private var context
    @State private var draft: SeasonDraft

    init(note: Note, season: Season?) {
        self.note = note
        self.season = season
        _draft = State(initialValue: SeasonDraft(note, season: season))
    }

    var body: some View {
        EditorSheet(title: "This season's commitment", canSave: !draft.commitment.trimmed.isEmpty, save: save) {
            VStack(alignment: .leading, spacing: 24) {
                Text("Filled in from what you've said. Change anything that isn't right.")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                if let season, !season.commitment.isEmpty {
                    Quoted(words: season.commitment, note: "It takes the place of this one, which stays in how your season has changed")
                }
                SeasonFields(draft: $draft, asksWhatRests: false, isPromise: true)
            }
        }
    }

    private func save() {
        let promised: Season
        if let season {
            let before = season.commitment
            draft.apply(to: season)
            if !before.isEmpty, before != season.commitment {
                season.changes.append(FormChange(date: Date(), from: before, to: season.commitment, reason: ""))
            }
            promised = season
        } else {
            promised = draft.makeSeason()
            context.insert(promised)
        }
        // One that started from a joint page isn't kept until now.
        if note.modelContext == nil {
            note.text = draft.commitment.trimmed
            note.isFromSeason = true
            context.insert(note)
        }
        note.keepGoing()
        promised.pageKey = note.key
        promised.pageFrom = Date()
        try? context.save()
    }
}
