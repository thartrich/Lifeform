import Foundation
import Observation
import SwiftData

/// Joint pages, and the turns people take on them. The pages have their own
/// store. What's only the owner's, such as which part of life a page belongs
/// to, is a JointSide in the private one.
@MainActor
@Observable
final class Together {
    static var shared: Together { Keeping.pick(own) { Together(container: Keeping.joint, defaults: Keeping.defaults) } }
    private static let own = Together(container: try? ModelContainer(for: JointPage.self, JointPerson.self, JointAnswer.self, JointLine.self,
                                                                     configurations: ModelConfiguration("Together", cloudKitDatabase: .none)),
                                      defaults: .standard)

    /// The most people besides the owner.
    static let limit = 5

    private(set) var pages: [JointPage] = []
    private var everyone: [JointPerson] = []
    private var said: [JointAnswer] = []
    private var kept: [JointLine] = []
    private var sides: [JointSide] = []
    private(set) var sitting: Sitting? {
        didSet { if sitting != oldValue { Sitting.save(sitting, in: defaults) } }
    }

    @ObservationIgnored private let container: ModelContainer?
    @ObservationIgnored private let defaults: UserDefaults
    private var context: ModelContext? { container?.mainContext }
    /// The private store, for the owner's side and their Log.
    @ObservationIgnored private var mine: ModelContext?

    /// False if the joint store couldn't open. The rest of Lifeform still works.
    var isAvailable: Bool { container != nil }

    private init(container: ModelContainer?, defaults: UserDefaults) {
        self.container = container
        self.defaults = defaults
        sitting = Sitting.saved(in: defaults)
        refresh()
    }

    func connect(_ context: ModelContext) {
        mine = context
        refresh()
    }

    private func refresh() {
        pages = ((try? context?.fetch(FetchDescriptor<JointPage>())) ?? []).sorted { $0.createdAt > $1.createdAt }
        everyone = ((try? context?.fetch(FetchDescriptor<JointPerson>())) ?? []).sorted { $0.place < $1.place }
        said = ((try? context?.fetch(FetchDescriptor<JointAnswer>())) ?? []).sorted { ($0.round, $0.place) < ($1.round, $1.place) }
        kept = ((try? context?.fetch(FetchDescriptor<JointLine>())) ?? []).sorted { $0.keptAt < $1.keptAt }
        sides = (try? mine?.fetch(FetchDescriptor<JointSide>())) ?? []
    }

    private func save() {
        try? context?.save()
        try? mine?.save()
        refresh()
    }

    // MARK: Reading a page

    func page(_ key: String) -> JointPage? { pages.first { $0.key == key } }
    func people(of page: JointPage) -> [JointPerson] { everyone.filter { $0.pageKey == page.key } }
    func answers(of page: JointPage, round: Int) -> [JointAnswer] { said.filter { $0.pageKey == page.key && $0.round == round } }
    func answers(of person: JointPerson, round: Int) -> [JointAnswer] { said.filter { $0.personKey == person.key && $0.round == round } }
    /// Oldest first.
    func lines(of page: JointPage) -> [JointLine] { kept.filter { $0.pageKey == page.key } }
    /// The one that stands. nil when it was opened again, or never written.
    func line(of page: JointPage) -> JointLine? { lines(of: page).last { $0.openedAt == nil } }
    func side(of page: JointPage) -> JointSide? { sides.first { $0.pageKey == page.key } }

    /// Whoever hasn't had a turn in the latest round.
    func waiting(on page: JointPage) -> [JointPerson] {
        let count = JointQuestions.list(for: page.round).count
        return people(of: page).filter { answers(of: $0, round: page.round).count < count }
    }

    /// "Sam and Ana", without the owner.
    func others(on page: JointPage) -> String { people(of: page).filter { !$0.isOwner }.map(\.name).formatted(.list(type: .and)) }

    func areas(of page: JointPage) -> [String] { side(of: page)?.areas ?? [] }
    func isUnderway(_ page: JointPage) -> Bool { page.finishedAt == nil && side(of: page)?.restingSince == nil }
    func pages(in area: String) -> [JointPage] { pages.filter { areas(of: $0).contains(area) } }

    /// The step to come back to, and when. Never anyone's answer.
    var waitingSteps: [(page: JointPage, day: Date, step: String)] {
        pages.compactMap { page in
            guard isUnderway(page), let side = side(of: page), let day = side.askAt, side.passes < 3 else { return nil }
            return (page, day, line(of: page)?.step ?? "")
        }
        .sorted { $0.day < $1.day }
    }

    /// The one Today brings back.
    func ready(_ now: Date = Date()) -> JointPage? { waitingSteps.first { $0.day <= now }?.page }

    // MARK: Starting and changing a page

    /// Takes only the words and names given here. Nothing else comes along.
    func start(title: String, owner: String, names: [String], areas: [String]) -> JointPage? {
        let names = names.map(\.trimmed).filter { !$0.isEmpty }.prefix(Self.limit)
        guard let context, !title.trimmed.isEmpty, !names.isEmpty else { return nil }
        let page = JointPage(title: title.trimmed)
        context.insert(page)
        context.insert(JointPerson(pageKey: page.key, name: owner.trimmed.isEmpty ? "Me" : owner.trimmed, place: 0, isOwner: true))
        for (index, name) in names.enumerated() {
            context.insert(JointPerson(pageKey: page.key, name: name, place: index + 1))
        }
        let side = JointSide(pageKey: page.key)
        side.areas = areas
        mine?.insert(side)
        save()
        return page
    }

    /// Only between rounds, so no one joins after others have answered.
    func add(_ name: String, to page: JointPage) {
        let people = people(of: page)
        guard !name.trimmed.isEmpty, !page.isRoundOpen, people.count <= Self.limit else { return }
        context?.insert(JointPerson(pageKey: page.key, name: name.trimmed, place: (people.last?.place ?? 0) + 1))
        save()
    }

    func setAreas(_ areas: [String], of page: JointPage) {
        side(of: page)?.areas = areas
        save()
    }

    func rest(_ page: JointPage) {
        side(of: page)?.restingSince = Date()
        saveAndPlan()
    }

    func finish(_ page: JointPage) {
        page.finishedAt = Date()
        side(of: page)?.askAt = nil
        saveAndPlan()
    }

    func pickUp(_ page: JointPage) {
        page.finishedAt = nil
        side(of: page)?.restingSince = nil
        side(of: page)?.passes = 0
        saveAndPlan()
    }

    func pass(_ page: JointPage) {
        side(of: page)?.pass()
        saveAndPlan()
    }

    /// It stops counting as agreed, and the page doesn't say who asked.
    func openLine(of page: JointPage) {
        line(of: page)?.openedAt = Date()
        side(of: page)?.askAt = nil
        saveAndPlan()
    }

    func remove(_ answer: JointAnswer) {
        // The place stays, left open, so the round still knows they had a turn.
        answer.words = ""
        save()
    }

    /// Everything on it, everyone's words included.
    func delete(_ page: JointPage) {
        let key = page.key
        for person in people(of: page) { context?.delete(person) }
        for answer in said where answer.pageKey == key { context?.delete(answer) }
        for line in lines(of: page) { context?.delete(line) }
        for side in sides where side.pageKey == key { mine?.delete(side) }
        context?.delete(page)
        saveAndPlan()
    }

    /// Their words, their name and their yes all go. With nobody else left, the
    /// page becomes the owner's own, and its key is returned.
    @discardableResult
    func stepOut(_ person: JointPerson, of page: JointPage, keepsLine: Bool) -> String? {
        guard !person.isOwner else { return nil }
        for answer in said where answer.personKey == person.key { context?.delete(answer) }
        for line in lines(of: page) where line.yes.contains(person.key) {
            if keepsLine {
                line.yes.removeAll { $0 == person.key }
            } else {
                if line.openedAt == nil { side(of: page)?.askAt = nil }
                context?.delete(line)
            }
        }
        context?.delete(person)
        save()
        let became = people(of: page).count < 2 ? becomeOwn(page) : nil
        saveAndPlan()
        return became
    }

    /// Moves the owner's own answers to a private page, and the line if it was
    /// left to them. nil when there was nothing of theirs to keep.
    private func becomeOwn(_ page: JointPage) -> String? {
        let owner = people(of: page).first { $0.isOwner }
        let answers = said.filter { $0.personKey == owner?.key && !$0.words.isEmpty }
        let lines = lines(of: page)
        defer { delete(page) }
        guard let mine, !answers.isEmpty || !lines.isEmpty else { return nil }
        let note = Note(page.title, createdAt: page.createdAt)
        note.keepGoing()
        note.pageSince = page.createdAt
        note.areas = areas(of: page)
        // The line comes first, so the next question follows the owner's own
        // words. The page itself sorts by date.
        note.said = lines.map { Said(date: $0.keptAt, ask: .want, question: "What we said together", text: $0.words) }
            + answers.map { Said(date: $0.date, ask: JointQuestions.ask(round: $0.round, place: $0.place), question: $0.question, text: $0.words) }
        if page.finishedAt != nil { note.finishedAt = page.finishedAt }
        note.restingSince = side(of: page)?.restingSince
        mine.insert(note)
        return note.key
    }

    private func saveAndPlan() {
        save()
        Task { await Reminders.shared.reschedule() }
    }

    // MARK: Sitting down together

    /// The next time through the questions, or the rest of one that stopped.
    func begin(_ page: JointPage) {
        if !page.isRoundOpen {
            page.round += 1
            page.isRoundOpen = true
        }
        pickUp(page)
        let waiting = waiting(on: page)
        var next = Sitting(pageKey: page.key, owner: ownerName(of: page), stage: .ask, waiting: waiting.map(\.key))
        if let first = waiting.first {
            next.question = answers(of: first, round: page.round).count
            if first.isOwner {
                next.draft = side(of: page)?.draft ?? ""
            } else {
                next.pass(to: .handOver)
            }
        } else {
            next.pass(to: .see)
        }
        side(of: page)?.draft = ""
        sit(next)
        if waiting.isEmpty { reveal() }
        save()
    }

    /// Everyone's last answers again, to write a line from.
    func look(_ page: JointPage) {
        guard !page.isRoundOpen else { return begin(page) }
        pickUp(page)
        var next = Sitting(pageKey: page.key, owner: ownerName(of: page), stage: .see)
        next.pass(to: .see)
        sit(next)
        markToday(page)
        save()
    }

    /// From here on it's all Lifeform shows.
    private func sit(_ next: Sitting) {
        AppState.shared.sheet = nil
        sitting = next
        DeviceLock.clearScreen()
        Reminders.shared.hold()
    }

    private func ownerName(of page: JointPage) -> String { people(of: page).first { $0.isOwner }?.name ?? "" }

    var sittingPage: JointPage? { sitting.flatMap { page($0.pageKey) } }
    /// Whoever has the device, while turns are being taken.
    var holder: JointPerson? { sitting?.waiting.first.flatMap { key in everyone.first { $0.key == key } } }

    func change(_ edit: (inout Sitting) -> Void) {
        guard var next = sitting else { return }
        edit(&next)
        sitting = next
    }

    /// "I'm in", or picking it up again.
    func takeTurn() {
        guard let page = sittingPage, let holder, sitting?.stage == .handOver || sitting?.stage == .steppingOut else { return }
        if holder.joinedAt == nil { holder.joinedAt = Date() }
        save()
        change {
            $0.stage = .ask
            $0.question = answers(of: holder, round: page.round).count
        }
    }

    /// Keeps the answer, or leaves it open, and moves to the next question or
    /// the next person.
    func answer(_ words: String) {
        guard sitting?.stage == .ask, let page = sittingPage, let holder, let place = sitting?.question else { return }
        let questions = JointQuestions.list(for: page.round)
        if questions.indices.contains(place) {
            context?.insert(JointAnswer(pageKey: page.key, personKey: holder.key, round: page.round, place: place,
                                        question: questions[place], words: words.trimmed))
            save()
        }
        if place + 1 < questions.count {
            change {
                $0.question = place + 1
                $0.draft = ""
            }
        } else {
            change { $0.waiting.removeFirst() }
            carryOn()
        }
    }

    /// Someone who's already on the page and would rather not answer this time.
    func skipTurn() {
        guard sitting?.stage == .handOver, let page = sittingPage, let holder, holder.joinedAt != nil else { return }
        let questions = JointQuestions.list(for: page.round)
        for place in answers(of: holder, round: page.round).count..<questions.count {
            context?.insert(JointAnswer(pageKey: page.key, personKey: holder.key, round: page.round, place: place,
                                        question: questions[place], words: ""))
        }
        save()
        change { $0.waiting.removeFirst() }
        carryOn()
    }

    /// "Not this time." Nothing about them is kept, not even that they were asked.
    func decline() {
        guard sitting?.stage == .handOver, let holder, holder.joinedAt == nil else { return }
        leavePage(holder, keepsLine: true, to: .declined)
    }

    func stepOutOfTurn(keepsLine: Bool) {
        guard sitting?.stage == .steppingOut, let holder else { return }
        leavePage(holder, keepsLine: keepsLine, to: .left)
    }

    private func leavePage(_ person: JointPerson, keepsLine: Bool, to stage: Sitting.Stage) {
        guard let page = sittingPage else { return }
        let key = person.key
        // Moved on first, so the turn never points at someone who's gone.
        change {
            $0.waiting.removeAll { $0 == key }
            $0.question = 0
            $0.pass(to: stage)
        }
        let became = stepOut(person, of: page, keepsLine: keepsLine)
        change { $0.becameKey = became }
    }

    /// To the next person, or to everyone's answers when there's no one left.
    func carryOn() {
        guard sittingPage != nil else { return }
        if sitting?.waiting.isEmpty == true {
            change { $0.pass(to: .see) }
            reveal()
        } else {
            change {
                $0.question = 0
                $0.pass(to: .handOver)
            }
        }
    }

    private func reveal() {
        guard let page = sittingPage else { return }
        page.isRoundOpen = false
        markToday(page)
        save()
    }

    /// In the owner's Log, that they sat down together that day and nothing more.
    private func markToday(_ page: JointPage) {
        guard let mine else { return }
        let notes = (try? mine.fetch(FetchDescriptor<Note>())) ?? []
        guard !notes.contains(where: { $0.jointKey == page.key && Calendar.current.isDateInToday($0.createdAt) }) else { return }
        let note = Note(page.title)
        note.jointKey = page.key
        note.areas = areas(of: page)
        note.keptAt = Date()
        mine.insert(note)
    }

    // MARK: The line

    func writeLine() {
        guard sitting?.stage == .see, let page = sittingPage else { return }
        change {
            $0.line = lines(of: page).last?.words ?? ""
            $0.step = ""
            $0.yes = []
            $0.stage = .line
        }
    }

    func toggleYes(_ person: JointPerson) {
        change {
            if $0.yes.contains(person.key) { $0.yes.removeAll { $0 == person.key } } else { $0.yes.append(person.key) }
        }
    }

    var canKeepLine: Bool {
        guard let sitting, sitting.stage == .line, let page = sittingPage else { return false }
        return !sitting.line.trimmed.isEmpty && people(of: page).allSatisfy { sitting.yes.contains($0.key) }
    }

    func keepLine(again: AskAgain) {
        guard canKeepLine, let sitting, let page = sittingPage else { return }
        if let current = line(of: page), current.words == sitting.line.trimmed {
            current.step = sitting.step.trimmed
            current.yes = sitting.yes
        } else {
            line(of: page)?.openedAt = Date()
            context?.insert(JointLine(pageKey: page.key, words: sitting.line.trimmed, step: sitting.step.trimmed, yes: sitting.yes))
        }
        side(of: page)?.askAt = again.date()
        side(of: page)?.passes = 0
        save()
        change { $0.stage = .kept }
    }

    /// Not agreeing is a fine place to stop. A line that stands stays as it was.
    func leaveOpen() {
        guard sitting?.stage == .see || sitting?.stage == .line else { return }
        if let page = sittingPage {
            // It came back today, so it doesn't come straight back again.
            if let askAt = side(of: page)?.askAt, askAt <= Date() { side(of: page)?.askAt = nil }
            save()
        }
        change { $0.stage = .leftOpen }
    }

    // MARK: Back to the owner

    /// False when it stays locked. The only way out of a sitting.
    func leave() async -> Bool {
        guard let before = sitting else { return true }
        if before.isPassed {
            guard await DeviceLock.open() else { return false }
        }
        // Someone may have carried on while the system was asking.
        guard let sitting, sitting.id == before.id, sitting.isPassed == before.isPassed else { return false }
        let page = sittingPage
        if let page, sitting.stage == .ask, holder?.isOwner == true { side(of: page)?.draft = sitting.draft }
        save()
        self.sitting = nil
        if let page {
            AppState.shared.openJoint(page)
        } else if let key = sitting.becameKey, let note = ((try? mine?.fetch(FetchDescriptor<Note>())) ?? []).first(where: { $0.key == key }) {
            AppState.shared.openPage(note)
        } else {
            AppState.shared.lifePath = []
            AppState.shared.section = .today
        }
        await Reminders.shared.reschedule()
        return true
    }
}
