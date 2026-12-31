import SwiftData
import SwiftUI

/// A reflection the person writes themselves. It's here whenever Apple
/// Intelligence isn't, and it stays once it's written.
struct OwnReflection: View {
    let period: Period
    let start: Date
    let isCurrent: Bool

    @Environment(\.modelContext) private var context
    @State private var page: PeriodReflection?
    @State private var text: String
    @State private var dictation = Dictation()

    init(period: Period, start: Date, isCurrent: Bool, page: PeriodReflection?) {
        self.period = period
        self.start = start
        self.isCurrent = isCurrent
        _page = State(initialValue: page)
        _text = State(initialValue: page?.summary ?? "")
    }

    private var question: String {
        "What do you want to remember from \(period == .day && isCurrent ? "today" : "this \(period.title.lowercased())")?"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("In your own words").eyebrow()
            Text(question).font(.lfTitle3).lineSpacing(3)
            AnswerField(text: $text, dictation: dictation, compact: true)
        }
        .card()
        .onChange(of: text) { write() }
        .onDisappear { try? context.save() }
    }

    /// Saved as they go. Clearing it takes it away.
    private func write() {
        guard !text.trimmed.isEmpty else {
            if let page { context.delete(page) }
            page = nil
            return
        }
        if let page {
            page.summary = text
        } else {
            let new = PeriodReflection(period: period, start: start, entryCount: 0, summary: text, themes: [], invitation: "")
            new.periodRaw = period.ownRaw
            context.insert(new)
            page = new
        }
    }
}

extension Period {
    /// How a reflection they wrote is kept apart from one Apple Intelligence wrote.
    var ownRaw: String { "own " + rawValue }
}
