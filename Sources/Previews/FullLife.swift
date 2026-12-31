#if DEBUG
import Foundation
import SwiftData

/// The life the full view shows: Ines, the invented person from the tour, with
/// the days around her story filled in. Everything here is made up. It lives
/// in memory and in a set of choices of its own, so it never reaches the
/// person's log.
final class FullLife {
    let container: ModelContainer
    let joint: ModelContainer
    let defaults: UserDefaults
    /// The stores made for this life, by their type.
    var stores: [ObjectIdentifier: AnyObject] = [:]

    private static let suite = "Lifeform.fullView"
    static let photos = URL.temporaryDirectory.appending(path: "LifeformFullView")

    init?() {
        guard let container = try? ModelContainer(for: Entry.self, PeriodReflection.self, Season.self, WorkbookPage.self, Note.self, JointSide.self,
                                                  configurations: ModelConfiguration("Full view", isStoredInMemoryOnly: true, cloudKitDatabase: .none)),
              let joint = try? ModelContainer(for: JointPage.self, JointPerson.self, JointAnswer.self, JointLine.self,
                                              configurations: ModelConfiguration("Full view together", isStoredInMemoryOnly: true, cloudKitDatabase: .none)),
              let defaults = UserDefaults(suiteName: Self.suite) else { return nil }
        self.container = container
        self.joint = joint
        self.defaults = defaults
        // Whatever the last one left behind.
        defaults.removePersistentDomain(forName: Self.suite)
        try? FileManager.default.removeItem(at: Self.photos)
    }

    /// Writes the life down. Only once it's the one showing, so every store it
    /// touches is its own.
    @MainActor
    func fill(now: Date = Date()) {
        guard Keeping.full === self else { return }
        let days = FullDays(now: now)
        chooseSettings(now)
        introduceInes()
        write(days)
        tellTogether(days)
        try? container.mainContext.save()
        try? joint.mainContext.save()
        SeasonPage.connect(container.mainContext)
        Together.shared.connect(container.mainContext)
    }

    // MARK: Choices

    @MainActor
    private func chooseSettings(_ now: Date) {
        // It looks the way the person has it.
        for key in [SettingsKey.appearance, SettingsKey.style] {
            defaults.set(UserDefaults.standard.string(forKey: key), forKey: key)
        }
        let choices: [String: Any] = [
            SettingsKey.onboarded: true, SettingsKey.introSeen: true,
            SettingsKey.values: "Finishing things. Being useful to someone by the end of the day.",
            SettingsKey.rhythm: Rhythm.daily.rawValue, SettingsKey.frequency: Frequency.never.rawValue,
            SettingsKey.nextIntention: "", SettingsKey.todayDraft: "", SettingsKey.monthDraft: "", SettingsKey.monthStepDraft: "", SettingsKey.suggestionsQuietUntil: 0.0,
            SettingsKey.principlesPerDay: 2, SettingsKey.setWeekday: 2, SettingsKey.lookBackWeekday: 1, SettingsKey.notifyWeekday: 2,
            SettingsKey.showsWords: true, SettingsKey.reminderHour: 7, SettingsKey.reminderMinute: 30,
            SettingsKey.lookBackHour: 21, SettingsKey.lookBackMinute: 0,
            SettingsKey.nudgeOnUnlock: false, SettingsKey.unlockOpensPractice: false, SettingsKey.limitToMorning: false,
            SettingsKey.morningStartHour: 5, SettingsKey.morningEndHour: 12,
            SettingsKey.lastHereAt: now, SettingsKey.lastSetAt: now, SettingsKey.openIntention: FullDays.today.intention,
        ]
        for (key, value) in choices { defaults.set(value, forKey: key) }
    }

    @MainActor
    private func introduceInes() {
        var profile = ProfileDraft()
        profile.name = "Ines"
        profile.about = "I run the front desk at a clinic. I like it best when something works again."
        profile.fullLife = "Something I fixed, someone it helped, and dinner at the table."
        ProfileStore.shared.save(profile)

        for (index, principle) in FullDays.principles.enumerated() {
            PrincipleStore.shared.save(Principle(id: principle.id, number: index + 1, title: principle.title, line: principle.line,
                                                 note: nil, questions: principle.questions))
        }

        _ = AreaStore.shared.add("Making")
        let places: [(String, Double?, String)] = [
            ("Work", 0.64, "Keep the people part. Hand off the phones."),
            ("Personal", 0.55, "Home before I'm empty."),
            ("Social", 0.72, "Jonas and I eat at the table."),
            ("Impact", nil, ""),
            ("Recreation", 0.35, "Swim when it rains."),
            ("Making", 0.82, "Saturday mornings at the bench."),
        ]
        for (area, closeness, line) in places {
            LifePlaces.shared.set(closeness, for: area)
            LifeLines.shared.set(line, for: area)
        }
    }

    // MARK: The log

    @MainActor
    private func write(_ days: FullDays) {
        let context = container.mainContext
        let entries = days.entries()
        entries.forEach(context.insert)
        days.seasons().forEach(context.insert)
        days.notes().forEach(context.insert)
        days.pages().forEach(context.insert)
        days.reflections(on: entries).forEach(context.insert)
    }

    // MARK: With Jonas

    @MainActor
    private func tellTogether(_ days: FullDays) {
        let shared = joint.mainContext
        let evening = days.day("11-08", 19)
        let page = JointPage(title: "Our weeknights")
        page.createdAt = evening
        page.isRoundOpen = false
        let ines = JointPerson(pageKey: page.key, name: "Ines", place: 0, isOwner: true)
        let jonas = JointPerson(pageKey: page.key, name: "Jonas", place: 1)
        ines.joinedAt = evening
        jonas.joinedAt = evening
        shared.insert(page)
        shared.insert(ines)
        shared.insert(jonas)
        let said = [(ines, "The table cleared, and both of us at it.", "I want to hear about your day before I'm tired."),
                    (jonas, "No work talk until we've eaten.", "I bring the office home and I don't like it.")]
        for (person, first, second) in said {
            for (place, words) in [first, second].enumerated() {
                let answer = JointAnswer(pageKey: page.key, personKey: person.key, round: 1, place: place,
                                         question: JointQuestions.opening[place], words: words)
                answer.date = evening
                shared.insert(answer)
            }
        }
        let line = JointLine(pageKey: page.key, words: "Table first. Work talk after.", step: "Tuesday, soup, phones in the drawer.",
                             yes: [ines.key, jonas.key])
        line.keptAt = evening
        shared.insert(line)

        let side = JointSide(pageKey: page.key)
        side.areas = ["Social"]
        side.askAt = days.fromNow(5)
        container.mainContext.insert(side)
        let sat = Note(page.title, createdAt: evening)
        sat.jointKey = page.key
        sat.areas = ["Social"]
        sat.keptAt = evening
        container.mainContext.insert(sat)
    }
}

/// Her days, moved so the story ends on the last Sunday before today. Every
/// day keeps its weekday, so Saturdays are still at the repair shop.
struct FullDays {
    let now: Date
    private let calendar = Calendar.current
    private let lastSunday: Date

    init(now: Date) {
        self.now = now
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let back = calendar.component(.weekday, from: today) - 1
        lastSunday = calendar.date(byAdding: .day, value: -(back == 0 ? 7 : back), to: today) ?? today
    }

    /// A day in the story, written as "11-08". It ends on "12-27", and the
    /// days after that count on as "12-28" and so on.
    func day(_ story: String, _ hour: Int = 8, _ minute: Int = 0) -> Date {
        let parts = story.split(separator: "-").compactMap { Int($0) }
        // Days from September 1, for the months the story runs through.
        let before = [9: 0, 10: 30, 11: 61, 12: 91]
        let offset = (before[parts[0]] ?? 0) + parts[1] - (91 + 27)
        let day = calendar.date(byAdding: .day, value: offset, to: lastSunday) ?? lastSunday
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    func fromNow(_ days: Int) -> Date {
        calendar.date(byAdding: .day, value: days, to: calendar.startOfDay(for: now)) ?? now
    }

    private func isPast(_ date: Date) -> Bool { date < calendar.startOfDay(for: now) }

    // MARK: Practices

    struct Line {
        var day = ""
        let intention: String
        var carried: Carried?
        var areas: [String] = []
        var gave = ""
        var drained = ""
    }

    static let today = Line(intention: "Home by six, whatever the phones say.")

    @MainActor
    func entries() -> [Entry] {
        var said = Self.answers
        var turn = 0
        var all: [Entry] = []
        for (index, line) in Self.lines.enumerated() where isPast(day(line.day)) {
            let entry = Entry(date: day(line.day, 7, 20 + index * 7 % 35), answers: answers(from: &said, turn: &turn, count: line.day.hasPrefix("12") ? 2 : 1),
                              intention: line.intention, durationSeconds: 200)
            if let carried = line.carried {
                entry.closedAt = day(line.day, 21, 10 + index * 11 % 40)
                entry.carried = carried
                entry.areas = line.areas
                entry.gave = line.gave
                entry.drained = line.drained
            }
            all.append(entry)
        }
        // This morning's, still being lived.
        let morning = calendar.date(bySettingHour: 7, minute: 25, second: 0, of: now) ?? now
        all.append(Entry(date: max(calendar.startOfDay(for: now), min(morning, now)), answers: answers(from: &said, turn: &turn, count: 2),
                         intention: Self.today.intention, durationSeconds: 210))
        return all
    }

    /// Her principles take turns, and Craft comes up most.
    private func answers(from said: inout [String: [String]], turn: inout Int, count: Int) -> [Answer] {
        let order = ["craft", "kindness", "plainly", "craft", "patience", "family"]
        return (0..<count).compactMap { _ in
            let id = order[turn % order.count]
            turn += 1
            guard let principle = Self.principles.first(where: { $0.id == id }), let words = said[id]?.first else { return nil }
            said[id]?.removeFirst()
            return Answer(principleID: id, principleTitle: principle.title, line: principle.line,
                          question: principle.questions[turn % principle.questions.count], text: words)
        }
    }

    // MARK: Seasons

    private static let seasonKey = "learning-with-my-hands"

    func seasons() -> [Season] {
        let before = Season(name: "Getting my evenings back", startedAt: day("9-01"), roughEnd: "", commitment: "Leave at five, three days a week.",
                            smallest: "Five once.", servesPrincipleID: "family")
        before.startedAt = calendar.date(byAdding: .month, value: -3, to: day("9-20")) ?? day("9-01")
        before.motive = "I was asleep on the couch by eight."
        before.areas = ["Personal"]
        before.endedAt = day("9-20", 18)

        let start = day("11-01", 10)
        let end = calendar.date(byAdding: .month, value: 3, to: start) ?? start
        let season = Season(name: "Learning with my hands", startedAt: start,
                            roughEnd: end.formatted(.dateTime.month(.wide)) + ", maybe",
                            commitment: "Saturday mornings at the repair shop.",
                            smallest: "Twenty minutes with the sandpaper.", servesPrincipleID: "craft")
        season.motive = "I want something at the end of the day I can point to."
        season.areas = ["Making"]
        season.key = Self.seasonKey
        season.lookingOutFor = "I trust my hands."
        season.mindset = "Slow is how it gets fixed."
        season.lastFelt = "Last winter, when I fixed my grandmother's chair."
        season.felt = [
            Felt(date: day("11-07", 13), words: "clumsy, and happy about it"),
            Felt(date: day("11-14", 12, 30), words: "slow"),
            Felt(date: day("11-22", 19), words: "tired of trying to keep up"),
            Felt(date: day("11-29", 9, 5), words: "The stool, once I stopped rushing it.", kind: .little),
            Felt(date: day("12-05", 12), words: "steady"),
            Felt(date: day("12-12", 13), words: "proud"),
            Felt(date: day("12-13", 18), words: "Saturday, when the lamp came on.", kind: .little),
            Felt(date: day("12-19", 12), words: "steady"),
        ]
        season.lookedBackAt = day("12-20", 18)
        season.resting = ["Impact"]
        season.changes = [FormChange(date: day("11-29", 9), from: "Repair one thing every week.", to: "Saturday mornings at the repair shop.",
                                     reason: "I stopped. Every week started to feel like homework. Saturdays never did.")]
        return [before, season]
    }

    // MARK: Notes, pages, habits and milestones

    func notes() -> [Note] {
        let restless = page("feeling restless. like I'm meant to be doing something else", on: day("9-28", 12, 40), areas: ["Making"])
        restless.opensWithFeeling = true
        say(restless, day("9-28", 12, 41), .feel, "What's missing right now?", "Something at the end of the day I can point to.")
        say(restless, day("9-28", 12, 43), .eased, "When did it last feel different?", "Last winter, when I fixed my grandmother's chair.", after: "at the end of the day")
        say(restless, day("9-28", 12, 44), .need, "What do you need right now?", "To make things work again. With my hands.", after: "I fixed my grandmother's chair")
        say(restless, day("9-28", 12, 46), .step, "What small piece of this could you have this week?", "Sand the kitchen stool, Thursday after work.", after: "With my hands")
        say(restless, day("10-04", 9, 10), .how, "How did it go?", "It took an hour. I never once looked at my phone.", after: "Sand the kitchen stool, Thursday after work.")
        restless.beginHabit(moment: "I clear the table", action: "ten minutes with my hands", now: day("10-04", 9, 12))
        _ = restless.answerHabit(.notReally, now: day("10-12", 20))
        restless.reshapeHabit(moment: "I clear the table", action: "the toolbox comes out", as: .smaller, now: day("10-12", 20, 1))
        for asked in ["10-19", "10-26", "11-02"] { _ = restless.answerHabit(.sometimes, now: day(asked, 20)) }
        _ = restless.answerHabit(.justHappens, now: day("11-30", 20))
        restless.tellWhatHelped("It lives under the table now.", now: day("11-30", 20, 1))
        _ = restless.answerHabit(.justHappens, now: day("12-20", 20))
        restless.keepHabitAsMine(now: day("12-20", 20, 1))
        restless.helpsRaw = Self.seasonKey

        let empty = page("I get home with nothing left for anyone", on: day("12-15", 21), areas: ["Personal"])
        empty.opensWithFeeling = true
        say(empty, day("12-15", 21, 1), .feel, "What's taking it out of you?", "The phones. By four I'm just a voice.")
        say(empty, day("12-15", 21, 3), .eased, "What helps, even a little?", "The quiet in the car before I go up.", after: "just a voice")
        say(empty, day("12-15", 21, 5), .need, "What would make it lighter?", "Not bringing the desk up the stairs with me.", after: "The quiet in the car")
        say(empty, day("12-15", 21, 6), .step, "What's the smallest version that still counts?", "Sit in the car for one song.", after: "bringing the desk up the stairs")
        say(empty, day("12-20", 18, 40), .how, "How did it go?", "I walked in and asked about his day first.", after: "Sit in the car for one song.")
        empty.beginHabit(moment: "I park the car", action: "one song before I go up", now: day("12-20", 18, 42))
        _ = empty.answerHabit(.sometimes, now: day("12-27", 18))
        empty.tellWhatHelped("The keys go in my pocket, not in my hand.", now: day("12-27", 18, 1))
        empty.lookingOutFor = "A whole dinner where I don't look at the clock."

        let swim = page("I miss swimming", on: day("12-13", 17), areas: ["Recreation"])
        say(swim, day("12-13", 17, 1), .want, "What would you like to be able to do?", "Swim a kilometer without thinking about work.")
        say(swim, day("12-13", 17, 3), .behind, "What would that give you?", "An hour when nobody can call me.", after: "without thinking about work")
        say(swim, day("12-13", 17, 5), .before, "What did it feel like?", "Loud, then completely quiet.", after: "nobody can call me")
        say(swim, day("12-13", 17, 6), .step, "What's the smallest version that still counts?", "Look up when the pool is open.", after: "completely quiet")
        say(swim, day("12-23", 19), .how, "How did it go?", "Wednesdays until nine. I found my goggles, too.", after: "Look up when the pool is open.")
        say(swim, day("12-23", 19, 2), .fit, "What's the next small step?", "Go once, even for ten minutes.", after: "Wednesdays until nine")
        swim.step = "Go once, even for ten minutes."
        // The one Today brings back, ahead of the habit when both are due.
        swim.askAt = fromNow(-1)

        let phones = page("I hate my job", on: day("10-14", 18, 5), areas: ["Work"])
        say(phones, day("10-14", 18, 6), .want, "What would be different if this went well?", "I'd see people, not a queue.")
        say(phones, day("10-14", 18, 8), .behind, "What's behind that?", "I like the person in front of me. It's the ringing I can't stand.", after: "not a queue")
        say(phones, day("10-14", 18, 10), .step, "What small piece of this could you have this week?", "Ask if someone else can take calls for the first hour.", after: "the ringing")
        say(phones, day("10-25", 10), .how, "How did it go?", "She said yes before I finished asking.", after: "Ask if someone else can take calls for the first hour.")
        say(phones, day("12-08", 18), .remember, "What do you want to remember from this?", "It wasn't the job. It was one part of it.")
        phones.finishedAt = day("12-08", 18, 1)

        let dog = page("maybe we get a dog", on: day("10-21", 20), areas: ["Social"])
        say(dog, day("10-21", 20, 1), .want, "What would be different if this went well?", "Someone would make us go outside.")
        dog.restingSince = day("11-05", 20)

        let lamp = plain("The lamp works. She took it home, and I was the one who fixed it.", on: day("12-12", 12, 30), areas: ["Making"])
        lamp.milestoneOn = day("12-12", 12, 30)
        lamp.milestoneOf = restless.key
        lamp.madePossible = "Ruth let me get it wrong twice."

        let mornings = plain("First hour of the day with no phone in it.", on: day("10-26", 9, 5), areas: ["Work"])
        mornings.milestoneOn = day("10-26", 9, 5)
        mornings.milestoneOf = phones.key
        mornings.madePossible = "I asked."

        return [restless, empty, swim, phones, dog, lamp, mornings,
                plain("The chair in the waiting room by the window wobbles. Bring the small screwdriver.", on: day("10-08", 13), areas: ["Work", "Making"]),
                plain("Ruth said yes. Saturday at nine.", on: day("11-01", 9, 30), areas: ["Making"]),
                plain("My hands smell of wood glue and I don't mind.", on: day("11-07", 13, 20), areas: ["Making"]),
                plain("Jonas put his phone in the drawer without being asked.", on: day("12-15", 20, 10), areas: ["Social"]),
                plain("Mom told me my grandfather kept a tin of screws, sorted. Nobody ever said.", on: day("12-24", 22), areas: ["Social", "Making"])]
            .filter { $0.createdAt <= now }
    }

    private func page(_ words: String, on date: Date, areas: [String]) -> Note {
        let note = plain(words, on: date, areas: areas)
        note.keepGoing()
        note.pageSince = date
        return note
    }

    private func plain(_ words: String, on date: Date, areas: [String]) -> Note {
        let note = Note(words, createdAt: date)
        note.keptAt = date
        note.areas = areas
        return note
    }

    private func say(_ note: Note, _ date: Date, _ ask: Ask, _ question: String, _ words: String, after quote: String? = nil) {
        note.said.append(Said(date: date, ask: ask, question: question, text: words, quote: quote))
        if ask.isStep { note.step = words }
    }

    // MARK: Workbook

    func pages() -> [WorkbookPage] {
        let areas = ["Work", "Personal", "Social", "Impact", "Recreation", "Making"]
        let october: [String: Double] = ["Work": 0.35, "Personal": 0.5, "Social": 0.45, "Recreation": 0.6, "Making": 0.08]
        let stand = page(.whereIStand, "10-11", 10,
                         items: Activity.whereIStand.blankItems(areas: areas).map { item in
                             october[item.text].map { Board.at(item, reach: 0.95 - $0 * 0.83) } ?? item
                         },
                         answers: ["asking pick": "Making", "asking": "Twenty minutes, and a surface I don't have to clear first."],
                         smallTry: "Clear the end of the kitchen table and leave it clear.")
        let work = page(.workAnyway, "10-18", 11,
                        items: cards(["Calming someone nervous": "I'd do it anyway", "Fixing the jammed printer": "I'd do it anyway",
                                      "Showing the new hire around": "Glad to be paid for it", "The morning schedule": "Glad to be paid for it",
                                      "Insurance calls": "Only for the pay", "Chasing late forms": "Only for the pay"]),
                        answers: ["more pick": "Fixing the jammed printer", "more": "People light up when it works again."],
                        smallTry: "Ask Ruth if the repair shop needs a hand one Saturday.")
        let refills = page(.whatRefillsMe, "12-09", 20,
                           items: cards(["Radio on, nobody talking": "Five minutes", "One song in the parked car": "Five minutes",
                                         "Sanding something": "An hour", "The long way home": "An hour",
                                         "A Saturday at the shop": "A day", "Mom's kitchen": "A day"]),
                           answers: ["next pick": "One song in the parked car"],
                           smallTry: "Thursday, before I go up.")
        // Begun and not finished, so it waits to be picked up.
        let small = page(.aSmallTry, "12-22", 21,
                         items: ["Open a repair table at the clinic", "One afternoon, for the staff", "Fix one thing a coworker brings in"].map { PageItem(text: $0) },
                         answers: [:], smallTry: "")
        small.keptAt = nil
        return [stand, work, refills, small]
    }

    private func cards(_ piles: KeyValuePairs<String, String>) -> [PageItem] {
        piles.map { PageItem(text: $0.key, pile: $0.value, isPlaced: true) }
    }

    private func page(_ activity: Activity, _ story: String, _ hour: Int, items: [PageItem], answers: [String: String], smallTry: String) -> WorkbookPage {
        let page = WorkbookPage(activity: activity)
        page.startedAt = day(story, hour)
        page.updatedAt = day(story, hour, 20)
        page.keptAt = day(story, hour, 20)
        page.items = items
        page.answers = activity.blankAnswers(commitment: "").map { blank in
            var answer = blank
            answer.text = answers[blank.id] ?? ""
            return answer
        }
        page.smallTry = smallTry
        return page
    }

    // MARK: Reflections

    /// Written ahead, in the way Apple Intelligence would. The week and the day
    /// under way have none, so it can be tried for real there.
    func reflections(on entries: [Entry]) -> [PeriodReflection] {
        [reflection(.month, "11-04", entries,
                    "You named a season and then stopped, and you said why in one line. What stayed was the stool, the toolbox and Saturday at nine. The days you called good had a radio in them, or your mother on the phone.",
                    ["Small repairs", "Leaving on time", "Asking"], "Notice what kept going while you weren't keeping track."),
         reflection(.month, "12-12", entries,
                    "You kept coming back to Saturdays. The lamp worked, and you noticed its owner's face before you noticed the lamp. Insurance calls came up on the days that drained you, and the table with Jonas on the days that didn't.",
                    ["Saturdays", "People you help", "The table"], "For the next month, notice what your hands already know."),
         reflection(.week, "12-23", entries,
                    "It was a week of small things finished before dinner. You wrote about quiet more than once: the pool, the car, your mother's kitchen after everyone had gone.",
                    ["Quiet", "Family"], "Let one evening be as slow as it wants to be.")]
    }

    private func reflection(_ period: Period, _ story: String, _ entries: [Entry], _ summary: String, _ themes: [String], _ invitation: String) -> PeriodReflection {
        let interval = period.interval(containing: day(story))
        return PeriodReflection(period: period, start: interval.start, entryCount: entries.filter { interval.holds($0.date) }.count,
                                summary: summary, themes: themes, invitation: invitation)
    }
}
#endif
