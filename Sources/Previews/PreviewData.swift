#if DEBUG
import SwiftData
import SwiftUI

/// Example mornings for Xcode's canvas previews. Not used in the app itself.
@MainActor
enum PreviewData {
    static let container: ModelContainer = {
        let container = try! ModelContainer(for: Entry.self, PeriodReflection.self, Season.self, WorkbookPage.self, Note.self, JointSide.self,
                                            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let samples: [String: [String]] = [
            "clarity": ["I want to arrive at the studio with nothing borrowed. Just my own eye on the work.",
                        "In the review at two. I'll notice when I start softening the idea to make it easier to agree with."],
            "all-in": ["Yes to the identity system. It's the work that feels like mine.",
                       "No to the extra pitch deck. It's a clearing for the real project."],
            "enough": ["A little tired, but clear. That's enough to begin.",
                       "Coffee, the quiet before everyone's online, and a blank canvas."],
            "revision": ["Last week's feedback is still washing over me. I can feel it rounding off some edges.",
                         "How I lead critiques. I'm learning to ask before I tell."],
            "truth": ["That I'm happiest when I'm making, not managing.",
                      "I want to slow down. That keeps rising."],
            "togetherhood": ["The two juniors on the team. I want them to leave today a bit more confident.",
                             "Sharing the type research openly instead of keeping it in my folder."],
            "long-view": ["The design-your-life idea itself. I may never see where it ends up.",
                          "Teaching. Every critique is a seed."],
        ]
        let intentions = ["Arrive whole to every conversation.", "Save my yes for the identity work.",
                          "Make before I manage.", "Ask before I tell.", "Be one good wave for the team.",
                          "Plant something small and real.", "Let what's true rise on its own.",
                          "Enough is here.", "Clear the noise, then go all in."]
        let calendar = Calendar.current
        for (i, daysAgo) in [1, 2, 3, 5, 6, 7, 9, 10, 12].enumerated() {
            let date = calendar.date(byAdding: .day, value: -daysAgo,
                                     to: calendar.date(bySettingHour: 8, minute: 10, second: 0, of: Date())!)!
            let answers = PrincipleStore.shared.steps(for: date, count: 3).enumerated().map { j, step in
                Answer(principleID: step.principle.id, principleTitle: step.principle.title,
                       line: step.principle.line, question: step.question,
                       text: samples[step.principle.id]?[(i + j) % 2] ?? "")
            }
            let entry = Entry(date: date, answers: answers,
                              intention: intentions[i % intentions.count],
                              durationSeconds: 240)
            if i % 3 != 2 {
                entry.closedAt = date.addingTimeInterval(13 * 3_600)
                entry.carried = i % 2 == 0 ? .yes : .partly
                entry.areas = i % 2 == 0 ? ["Work", "Impact"] : ["Personal", "Social"]
                entry.gave = "The first half hour, before anyone was up."
                entry.drained = i % 2 == 0 ? "" : "Three calls in a row."
            }
            container.mainContext.insert(entry)
        }
        let season = Season(name: "Work that means something", roughEnd: "March or April",
                            commitment: "Write before email, one morning a week.",
                            smallest: "One paragraph", servesPrincipleID: "all-in")
        season.areas = ["Work", "Impact"]
        season.lookingOutFor = "I like what I make again."
        season.mindset = "I don't have to finish it to begin it."
        season.lastFelt = "Sunday with the sketchbook, no one asking for it."
        season.alsoServesPrincipleID = "enough"
        season.startedAt = calendar.date(byAdding: .day, value: -24, to: Date())!
        for (daysAgo, words) in [(20, "rushed"), (15, "lighter"), (12, "rushed"), (6, "steady"), (4, "lighter"), (1, "clear")] {
            season.feel(words, now: calendar.date(byAdding: .day, value: -daysAgo, to: Date())!)
        }
        season.feel("Thursday, before anyone else was up.", .little, now: calendar.date(byAdding: .day, value: -7, to: Date())!)
        season.resting = ["Recreation"]
        season.changes = [FormChange(date: calendar.date(byAdding: .day, value: -6, to: Date())!,
                                     from: "Write before email, two mornings a week.",
                                     to: "Write before email, one morning a week.",
                                     reason: "Two was more than this month has room for.")]
        container.mainContext.insert(season)
        let page = Note("Let's get started on some fitness goals", createdAt: calendar.date(byAdding: .day, value: -30, to: Date())!)
        page.areas = ["Personal"]
        page.keepGoing()
        page.answer("Hike all day with Sam and not be the slow one.", to: .want, question: Ask.want.questions[0], again: .never)
        page.lookingOutFor = "Hike all day with Sam"
        page.beginHabit(moment: "I pour my coffee", action: "shoes on and out the door", now: calendar.date(byAdding: .day, value: -20, to: Date())!)
        page.moveHabit(to: .sometimes)
        page.setHelps(true, season)
        container.mainContext.insert(page)
        let moment = Note("Ran the whole loop without stopping.")
        moment.keptAt = Date()
        moment.milestoneOn = calendar.date(byAdding: .day, value: -4, to: Date())
        moment.milestoneOf = page.key
        moment.areas = ["Personal"]
        container.mainContext.insert(moment)
        let week = Period.week.interval(containing: Date())
        container.mainContext.insert(PeriodReflection(
            period: .week, start: week.start, entryCount: -1,
            summary: "This week you kept returning to the difference between making and managing. You named the identity work as your yes more than once, and you noticed yourself softening ideas to make them easier to agree with.",
            themes: ["Making over managing", "A clear yes", "Leading by asking"],
            invitation: "Let one no make room for something you'd be all in on."))
        return container
    }()

    static var sampleEntry: Entry {
        (try? container.mainContext.fetch(FetchDescriptor<Entry>(sortBy: [SortDescriptor(\.date, order: .reverse)])).first)!
    }
}

#Preview("App") { RootView().modelContainer(PreviewData.container) }
#Preview("Today") { TodayView().modelContainer(PreviewData.container) }
#Preview("Practice") { PracticeView().modelContainer(PreviewData.container) }
#Preview("Evening close") { CloseView(entry: PreviewData.sampleEntry).modelContainer(PreviewData.container) }
#Preview("Share a card") { ShareSeasonView(season: (try? PreviewData.container.mainContext.fetch(FetchDescriptor<Season>()))!.first!).modelContainer(PreviewData.container) }
#Preview("Season") { NavigationStack { SeasonView() }.modelContainer(PreviewData.container) }
#Preview("New season") { SeasonSetupView().modelContainer(PreviewData.container) }
#Preview("Welcome") { WelcomeView(mode: .tryAsNew).modelContainer(PreviewData.container) }
#Preview("Tour") { TourView() }
#Preview("Profile") { ProfileSheetView().modelContainer(PreviewData.container) }
#Preview("All activities") { NavigationStack { WorkbookView() }.modelContainer(PreviewData.container) }
#Preview("Parts") { PartsView().modelContainer(PreviewData.container) }
#Preview("My designed life") { LifeSection().modelContainer(PreviewData.container) }
#Preview("Area") { NavigationStack { AreaView(area: "Work") }.modelContainer(PreviewData.container) }
#Preview("Look back") { LogView().modelContainer(PreviewData.container) }
#Preview("Entry") { NavigationStack { EntryDetailView(entry: PreviewData.sampleEntry) }.modelContainer(PreviewData.container) }
#Preview("Insights") { InsightsView().modelContainer(PreviewData.container) }
#Preview("Settings") { SettingsView() }
#endif
