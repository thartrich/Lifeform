import SwiftData
import SwiftUI

/// The one next step a page can offer, drawn from what's already on it. It
/// starts from the person's own words, and "not now" keeps it quiet until they
/// say something new there. Nothing here plans a reminder or adds to Today.
///
/// This is the place to reword what's asked.
enum NextStep: Equatable {
    /// A step they tried could become a habit.
    case habit(from: String)
    /// A habit became theirs. What could it make room for?
    case room(after: String)
    /// What made a milestone possible hasn't been said.
    case whatMadeIt
    /// What made it possible could be kept going.
    case keepGoing(made: String)

    var question: String {
        switch self {
        case .habit: "Would you like this to become a habit?"
        case .room: "What could this make room for?"
        case .whatMadeIt: "What made it possible?"
        case .keepGoing: "Would you like to keep that going?"
        }
    }

    /// Their words, before the question that follows from them. Longer ones
    /// are shown whole above it.
    var quote: String? {
        switch self {
        case .habit(let words), .keepGoing(let words): words
        case .room, .whatMadeIt: nil
        }
    }

    static let quoteLimit = 90

    /// For the small thing at the end of an activity.
    static let activityQuestion = "Would you like to keep going with this?"

    /// An answer that opens like this says it didn't happen, so a habit isn't
    /// put forward. It can still be made from the page.
    static func soundsUndone(_ words: String) -> Bool {
        let plain = words.lowercased().replacingOccurrences(of: "’", with: "'")
        let first = plain.split { !($0.isLetter || $0 == "'") }.map(String.init)
        let starts: Set<String> = ["no", "nope", "not", "badly", "didn't", "couldn't", "forgot", "never", "haven't", "hard", "harder", "terrible", "terribly", "awful"]
        if let word = first.first, starts.contains(word) { return true }
        let others: Set<String> = ["didn't", "couldn't", "forgot", "never", "haven't"]
        return first.prefix(3).contains { others.contains($0) }
    }
}

extension Note {
    /// What they said last, in a word. A step they passed on stays quiet
    /// while this is the same.
    private var latest: String {
        isMilestone ? "made \(madePossible)" : "said \(said.last?.id.uuidString ?? "")"
    }

    func passNextStep() { passedOn = latest }

    /// One at most. `isFree` is false while a habit is growing on another page,
    /// since one grows at a time.
    func nextStep(isFree: Bool) -> NextStep? {
        guard passedOn != latest else { return nil }
        // After words like these, help comes first and nothing is asked.
        guard !Care.isNeeded(for: [text, madePossible, said.last?.text ?? ""].joined(separator: ". ")) else { return nil }
        if isMilestone { return madePossible.isEmpty ? .whatMadeIt : .keepGoing(made: madePossible) }
        guard isUnderway, let last = said.last else { return nil }
        if last.ask == .habit, last.question == Habit.yoursNow, lookingOutFor.isEmpty { return .room(after: last.text) }
        if canBecomeHabit, isFree, last.ask == .how, !NextStep.soundsUndone(last.text) { return .habit(from: last.text) }
        return nil
    }
}

extension Note {
    /// A page for what made a milestone possible.
    func pageToKeepGoing(in context: ModelContext) -> Note {
        let page = Note(madePossible)
        page.areas = areas
        page.keepGoing()
        context.insert(page)
        return page
    }
}

extension WorkbookPage {
    /// The small thing at the end has nowhere to go yet.
    var canKeepGoing: Bool {
        !smallTry.trimmed.isEmpty && noteKey.isEmpty && !Care.isNeeded(for: smallTry)
    }

    /// Gives the small thing a page that asks how it went in a week. The page
    /// is called by what they wrote on the way to it, when there's some.
    @MainActor
    @discardableResult
    func keepGoing(in context: ModelContext) -> Note {
        let step = smallTry.trimmed
        let written = answers.last { !$0.isChoice && $0.id != "commitment" && !$0.text.trimmed.isEmpty }?.text.trimmed ?? ""
        let note = Note(written.isEmpty || written.count > 140 || Care.isNeeded(for: written) ? step : written)
        let chosen = answers.first { $0.isChoice && !$0.text.trimmed.isEmpty }?.text ?? ""
        note.areas = (activity.area ?? AreaStore.shared.area(named: chosen)).map { [$0] } ?? []
        note.keepGoing()
        note.answer(step, to: .step, question: activity.smallTryQuestion, again: .week)
        context.insert(note)
        noteKey = note.key
        try? context.save()
        return note
    }
}

/// How a milestone came to be: first words, the step that was tried, the habit
/// that stuck, and the day it happened. Only what's there.
struct WayHere: Identifiable {
    let date: Date
    let title: String
    let words: String
    var id: String { "\(title) \(words) \(date.timeIntervalSince1970)" }

    static func to(_ milestone: Note, from page: Note, calendar: Calendar = .current) -> [WayHere] {
        let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: milestone.day)) ?? milestone.day
        let wish = page.firstWish
        var way: [WayHere] = []
        if wish.date < end { way.append(WayHere(date: wish.date, title: "You said", words: wish.words)) }
        if let step = page.said.last(where: { $0.ask.isStep && $0.date < end }) {
            way.append(WayHere(date: step.date, title: "You tried", words: step.text))
        }
        for habit in page.yours {
            if let since = habit.mineSince, since < end { way.append(WayHere(date: since, title: "It became yours", words: habit.words)) }
        }
        way.sort { $0.date < $1.date }
        return way + [WayHere(date: milestone.day, title: "It happened", words: milestone.text)]
    }
}

// MARK: - On a page

/// One next step under the main thing on a page. `help` is for a line that
/// offers to find or arrange something, when a step has one.
struct NextStepCard<Fields: View, Help: View>: View {
    var eyebrow = "From here"
    var quote: String?
    let question: String
    var detail = ""
    let yes: String
    let no: String
    var canGo = true
    let go: () -> Void
    let pass: () -> Void
    @ViewBuilder let fields: Fields
    @ViewBuilder let help: Help

    private var isShort: Bool { (quote?.count ?? 0) <= NextStep.quoteLimit }

    private var asked: Text {
        guard let quote, isShort else { return Text(question) }
        return Text("\(Text("“\(quote)”").foregroundStyle(Theme.tealLabel)) \(Text(question))")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(eyebrow).eyebrow()
            if let quote, !isShort { Quoted(words: quote, note: "You said") }
            asked
                .font(.lfTitle3.weight(.bold))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !detail.isEmpty { Text(detail).font(.lfCallout).foregroundStyle(.secondary).lineSpacing(3) }
            fields
            WrapLayout(spacing: 10) {
                Button(yes, action: go).buttonStyle(InkButtonStyle(isSmall: true)).disabled(!canGo)
                Button(no, action: pass).buttonStyle(OutlineButtonStyle(isSmall: true))
            }
            help
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.tealLabel, lineWidth: 1.5))
    }
}

extension NextStepCard where Help == EmptyView {
    init(eyebrow: String = "From here", quote: String? = nil, question: String, detail: String = "", yes: String, no: String,
         canGo: Bool = true, go: @escaping () -> Void, pass: @escaping () -> Void, @ViewBuilder fields: () -> Fields) {
        self.init(eyebrow: eyebrow, quote: quote, question: question, detail: detail, yes: yes, no: no, canGo: canGo, go: go, pass: pass,
                  fields: fields, help: { EmptyView() })
    }
}

extension NextStepCard where Fields == EmptyView, Help == EmptyView {
    init(eyebrow: String = "From here", quote: String? = nil, question: String, detail: String = "", yes: String, no: String,
         go: @escaping () -> Void, pass: @escaping () -> Void) {
        self.init(eyebrow: eyebrow, quote: quote, question: question, detail: detail, yes: yes, no: no, go: go, pass: pass,
                  fields: { EmptyView() }, help: { EmptyView() })
    }
}

/// The way to a milestone, oldest first.
struct WayHereView: View {
    let way: [WayHere]
    let areas: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("How you got here").eyebrow()
            VStack(alignment: .leading, spacing: 18) {
                ForEach(way) { stop in
                    HStack(alignment: .firstTextBaseline, spacing: 14) {
                        Circle()
                            .fill(areas.first.map { Theme.area($0).label } ?? Theme.tealLabel)
                            .frame(width: 9, height: 9)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(stop.date.formatted(.dateTime.month(.wide).day())) · \(stop.title)")
                                .font(.lfCaption)
                                .foregroundStyle(.secondary)
                            Text(stop.words).font(.lfBodyMedium).lineSpacing(3).textSelection(.enabled)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}
