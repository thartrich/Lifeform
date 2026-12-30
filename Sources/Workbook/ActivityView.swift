import SwiftData
import SwiftUI

/// What the activity screen opens with: a new page or one already begun.
struct ActivityStart: Identifiable {
    let activity: Activity
    var page: WorkbookPage?

    var id: String { activity.rawValue + (page.map { "\($0.startedAt.timeIntervalSince1970)" } ?? "") }
}

/// One activity, a question at a time. Everything is saved as it's written, so
/// it can be left at any point and picked up another day.
struct ActivityView: View {
    let activity: Activity

    private enum Stage: Hashable {
        case question(Int)
        case smallTry
        case close
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @AppStorage(SettingsKey.nextIntention) private var nextIntention = ""
    @Query(sort: \Entry.date, order: .reverse) private var entries: [Entry]
    @Query(sort: \Season.startedAt, order: .reverse) private var seasons: [Season]
    @Query(sort: \WorkbookPage.updatedAt, order: .reverse) private var pages: [WorkbookPage]

    /// nil until there's something to keep.
    @State private var page: WorkbookPage?
    @State private var answers: [PageAnswer] = []
    @State private var blank: [PageAnswer] = []
    @State private var smallTry = ""
    @State private var stage: Stage = .question(0)
    @State private var isReady = false
    @State private var dictation = Dictation()

    init(start: ActivityStart) {
        activity = start.activity
        _page = State(initialValue: start.page)
    }

    private var season: Season? { seasons.first { $0.endedAt == nil } }

    /// The page before this one, to read beside it.
    private var lastTime: WorkbookPage? {
        pages.first { $0.activity == activity && $0.keptAt != nil && $0.persistentModelID != page?.persistentModelID }
    }

    var body: some View {
        ZStack {
            Paper()
            ScrollView {
                content
                    .frame(maxWidth: 560, alignment: .leading)
                    .padding(24)
                    .frame(maxWidth: .infinity)
            }
            .id(stage)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaBar(edge: .top) { topBar }
            .safeAreaBar(edge: .bottom) { bottomBar }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .scrollEdgeEffectStyle(.soft, for: .bottom)
        }
        .tint(Theme.tealLabel)
        .animation(.easeInOut(duration: 0.35), value: stage)
        .onAppear(perform: open)
        .onChange(of: answers) { write() }
        .onChange(of: smallTry) { write() }
        .onDisappear {
            dictation.release()
            try? context.save()
        }
        #if os(macOS)
        .frame(minWidth: 560, minHeight: 560)
        #endif
    }

    // MARK: Questions

    @ViewBuilder
    private var content: some View {
        switch stage {
        case .question(let index):
            if answers.indices.contains(index) { question(index) }
        case .smallTry:
            VStack(alignment: .leading, spacing: 20) {
                heading("One small thing", activity.smallTryQuestion)
                if let asking = answers.first(where: { $0.id == "asking" || $0.id == "hard day" }) {
                    said(asking.text, note: "You said")
                }
                AnswerField(text: $smallTry, dictation: dictation)
            }
        case .close:
            VStack(alignment: .leading, spacing: 20) {
                heading("Something to try", "“\(smallTry.trimmed)”")
                Text("Carry it as your next intention, or just keep the page.")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
            }
        }
    }

    private func question(_ index: Int) -> some View {
        let answer = answers[index]
        return VStack(alignment: .leading, spacing: 20) {
            heading(answer.label, answer.question)
            if answer.id == "gave around" || answer.id == "drained around" {
                said(answers[index - 1].text, note: "You said")
            }
            if answer.id == "nobody" || answer.id == "hard day" {
                said(answers.first { $0.id == "reasons" }?.text ?? "", note: "Your reasons")
            }
            if answer.id == "reasons" {
                said(season?.motive ?? "", note: "When you made the commitment")
            }
            AnswerField(text: text(at: index), dictation: dictation)
            if answer.id == "gave" { evenings(\.gave, index) }
            if answer.id == "drained" { evenings(\.drained, index) }
            if let lastTime, answer.id != "commitment",
               let before = lastTime.answers.first(where: { $0.id == answer.id }) {
                said(before.text, note: "Last time, " + lastTime.startedAt.formatted(.dateTime.month(.wide).day()))
            }
        }
    }

    private func heading(_ eyebrow: String, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(eyebrow).eyebrow()
            Text(title).font(.lfTitle).lineSpacing(4)
        }
    }

    /// The person's own words from earlier.
    @ViewBuilder
    private func said(_ words: String, note: String) -> some View {
        if !words.trimmed.isEmpty { Quoted(words: words.trimmed, note: note) }
    }

    /// Recent evening notes, to begin from with a tap.
    @ViewBuilder
    private func evenings(_ words: KeyPath<Entry, String>, _ index: Int) -> some View {
        let recent = Array(entries.filter { !$0[keyPath: words].trimmed.isEmpty }.prefix(4))
        if !recent.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("From your evenings").eyebrow()
                ForEach(recent) { entry in
                    Button { answers[index].text = entry[keyPath: words] } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(entry.date.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                                .font(.lfCaption)
                                .foregroundStyle(.secondary)
                            Text(entry[keyPath: words])
                                .font(.lfBody)
                                .lineSpacing(3)
                                .multilineTextAlignment(.leading)
                        }
                        .foregroundStyle(Theme.ink)
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .modifier(SoftFill())
                        .contentShape(RoundedRectangle(cornerRadius: 18))
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Uses this note as your answer")
                }
            }
            .padding(.top, 8)
        }
    }

    private func text(at index: Int) -> Binding<String> {
        Binding {
            answers.indices.contains(index) ? answers[index].text : ""
        } set: { new in
            if answers.indices.contains(index) { answers[index].text = new }
        }
    }

    // MARK: Bars

    /// The menu goes to any question, in any order.
    private var topBar: some View {
        HStack {
            Button("Close", systemImage: "xmark") { dismiss() }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .keyboardShortcut(.cancelAction)
            Spacer()
            Menu {
                ForEach(answers.indices, id: \.self) { index in
                    Button(answers[index].label) { go(to: .question(index)) }
                }
                Button("One small thing") { go(to: .smallTry) }
            } label: {
                Text(activity.title).font(.lfBodyMedium)
            }
            .menuStyle(.button)
            .buttonStyle(.borderless)
            .fixedSize()
            Spacer()
            Color.clear.frame(width: 24, height: 24)
        }
        .padding()
    }

    private var bottomBar: some View {
        HStack(spacing: 14) {
            if stage != .question(0) {
                Button("Back", action: back)
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.tealLabel)
            }
            Spacer()
            switch stage {
            case .question:
                Button("Next", action: next).buttonStyle(.ink)
            case .smallTry:
                Button(smallTry.trimmed.isEmpty ? "Keep the page" : "Next", action: next).buttonStyle(.ink)
            case .close:
                Button("Keep the page") { keep(carrying: false) }.buttonStyle(.outline)
                Button("Carry it") { keep(carrying: true) }.buttonStyle(.ink)
            }
        }
        .padding()
    }

    private func next() {
        switch stage {
        case .question(let index): go(to: index + 1 < answers.count ? .question(index + 1) : .smallTry)
        case .smallTry: if smallTry.trimmed.isEmpty { keep(carrying: false) } else { go(to: .close) }
        case .close: break
        }
    }

    private func back() {
        switch stage {
        case .question(let index): go(to: .question(max(0, index - 1)))
        case .smallTry: go(to: .question(max(0, answers.count - 1)))
        case .close: go(to: .smallTry)
        }
    }

    private func go(to next: Stage) {
        dictation.release()
        try? context.save()
        stage = next
    }

    // MARK: Keeping

    private func open() {
        guard !isReady else { return }
        blank = activity.blankAnswers(areas: AreaStore.shared.all, commitment: season?.commitment ?? "")
        if let page {
            answers = page.answers
            smallTry = page.smallTry
            // Back to where they left off.
            if page.keptAt == nil {
                let empty = page.answers.firstIndex { $0.text.trimmed.isEmpty }
                stage = empty.map { Stage.question($0) } ?? .smallTry
            }
        } else {
            answers = blank
        }
        isReady = true
    }

    /// Saves as they go. Nothing is kept until there's something written.
    private func write() {
        guard isReady else { return }
        if page == nil {
            guard answers != blank || !smallTry.trimmed.isEmpty else { return }
            let new = WorkbookPage(activity: activity)
            context.insert(new)
            page = new
        }
        guard let page, page.answers != answers || page.smallTry != smallTry else { return }
        page.answers = answers
        page.smallTry = smallTry
        page.updatedAt = Date()
    }

    private func keep(carrying: Bool) {
        dictation.release()
        write()
        if let page, page.keptAt == nil { page.keptAt = Date() }
        if carrying { nextIntention = smallTry.trimmed }
        try? context.save()
        if page != nil { Reminders.shared.markHere() }
        dismiss()
    }
}

/// Words from earlier, with a line beside them and a note on where they're from.
struct Quoted: View {
    let words: String
    let note: String

    var body: some View {
        HStack(spacing: 14) {
            Rectangle().fill(Theme.tealLabel).frame(width: 2)
            VStack(alignment: .leading, spacing: 4) {
                Text(note).font(.lfCaption).foregroundStyle(.secondary)
                Text(words).font(.lfBody).lineSpacing(3)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}
