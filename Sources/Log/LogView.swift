import SwiftData
import SwiftUI

/// Look back: every entry, newest first. The code calls it the Log.
struct LogView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Entry.date, order: .reverse) private var entries: [Entry]
    @Bindable private var state = AppState.shared
    @Query(sort: \Note.createdAt, order: .reverse) private var notes: [Note]
    @Query private var seasons: [Season]
    @State private var letGo: LogItem?
    #if os(iOS)
    @State private var width: CGFloat = 0
    #endif

    private var items: [LogItem] { LogItem.all(entries, notes, seasons) }
    private var hasMilestones: Bool { state.logMilestones || notes.contains(where: \.isMilestone) }
    private var shown: [LogItem] {
        let items = state.logMilestones ? items.filter(\.isMilestone) : items
        guard let area = state.logArea else { return items }
        return items.filter { $0.areas.contains(area) }
    }
    /// The tabs arrive with the first area someone marks.
    private var showsTabs: Bool { hasMilestones || state.logArea != nil || items.contains { !$0.areas.isEmpty } }

    @ViewBuilder
    private var nothingTouched: some View {
        if shown.isEmpty, state.logMilestones || state.logArea != nil {
            Group {
                if state.logMilestones {
                    Text("No moments here yet.")
                } else if let area = state.logArea {
                    Text("No days have touched \(AreaStore.shared.name(of: area)) yet.")
                }
            }
            .font(.lfBody)
            .foregroundStyle(.secondary)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if items.isEmpty { empty } else { list }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Paper())
            .navigationTitle(AppSection.log.title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { LookBackSwitch() }
            .navigationDestination(for: LogItem.self) { LogItemView(item: $0) }
            // A thought's page leads to its workbook pages here, too.
            .navigationDestination(for: LifeStop.self) { LifeStopView(stop: $0) }
        }
        .confirmationDialog("Delete this entry?", isPresented: isLettingGo, titleVisibility: .visible, presenting: letGo) { item in
            Button("Delete", role: .destructive) { delete(item) }
        } message: { _ in
            Text("What you wrote that day will be gone.")
        }
    }

    /// It scrolls, even with nothing in it. Without a scroll view underneath,
    /// the Mac fills the top bar with plain white, whatever the style.
    private var empty: some View {
        ScrollView {
            ContentUnavailableView("Nothing here yet",
                                   systemImage: "sunrise",
                                   description: Text("Your first practice, or anything you say on Today, will appear here."))
                .containerRelativeFrame([.horizontal, .vertical])
                .overlay(alignment: .top) { LogTitle().column() }
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollEdgeEffectStyle(.soft, for: .top)
    }

    #if os(macOS)
    /// The same plain scroll view as the other screens, so the top bar matches.
    private var list: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                LogTitle().padding(.bottom, 24)
                if showsTabs { tabs.padding(.bottom, 20) }
                nothingTouched
                ForEach(shown) { item in
                    NavigationLink(value: item) {
                        LogRow(item: item)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Delete…", systemImage: "trash", role: .destructive) { letGo = item }
                    }
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
            }
            .column()
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
    }
    #else
    /// A list on iPhone, for swiping to delete.
    private var list: some View {
        List {
            LogTitle()
                .listRowInsets(insets(top: 24, bottom: 12))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            if showsTabs {
                tabs
                    .listRowInsets(insets(top: 12, bottom: 12))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            if shown.isEmpty {
                nothingTouched
                    .listRowInsets(insets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            ForEach(shown) { item in
                NavigationLink(value: item) { LogRow(item: item) }
                    .listRowInsets(insets())
                    .listRowBackground(Color.clear)
            }
            .onDelete { offsets in
                for item in offsets.map({ shown[$0] }) { delete(item) }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    /// In line with the column the other screens share.
    private func insets(top: CGFloat = 8, bottom: CGFloat = 8) -> EdgeInsets {
        let side = max(24, (width - 640) / 2)
        return EdgeInsets(top: top, leading: side, bottom: bottom, trailing: side)
    }
    #endif

    /// Moments have a tab of their own, beside the parts of life.
    private var tabs: some View {
        VStack(alignment: .leading, spacing: 12) {
            if hasMilestones {
                Picker("Show", selection: $state.logMilestones) {
                    Text("Everything").tag(false)
                    Text("Moments").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 280)
            }
            AreaTabs(selection: $state.logArea)
        }
    }

    private var isLettingGo: Binding<Bool> {
        Binding { letGo != nil } set: { if !$0 { letGo = nil } }
    }

    private func delete(_ item: LogItem) {
        // My designed life may still have it open.
        AppState.shared.lifePath.removeAll { $0 == .log(item) }
        switch item {
        case .entry(let entry): context.delete(entry)
        case .note(let note): context.delete(note)
        case .felt(let week):
            let gone = Set(week.felt.map(\.id))
            week.season.felt.removeAll { gone.contains($0.id) }
        }
        try? context.save()
    }
}

struct LogRow: View {
    let item: LogItem

    var body: some View {
        switch item {
        case .entry(let entry): EntryRow(entry: entry)
        case .note(let note): NoteRow(note: note)
        case .felt(let week): FeltWeekRow(week: week)
        }
    }
}

struct LogItemView: View {
    let item: LogItem

    var body: some View {
        switch item {
        case .entry(let entry): EntryDetailView(entry: entry)
        case .note(let note):
            if Together.shared.page(note.jointKey) != nil { JointPageView(pageKey: note.jointKey) }
            else if note.isMilestone { MilestoneView(note: note) }
            else if note.isPage { ThoughtView(note: note) } else { NoteView(note: note) }
        case .felt(let week): FeltWeekView(week: week)
        }
    }
}

/// A week of how a season felt, in their words.
struct FeltWeekRow: View {
    let week: FeltWeek

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Week of " + week.start.formatted(.dateTime.month(.abbreviated).day()) + ", how it felt").eyebrow()
                Spacer(minLength: 12)
                AreaDots(areas: week.season.areas)
            }
            Text(week.words).font(.lfBodyMedium).lineLimit(2).multilineTextAlignment(.leading)
        }
        .padding(.vertical, 4)
    }
}

struct NoteRow: View {
    let note: Note

    private var kind: String {
        if note.isMilestone { return ", a moment" }
        if !note.jointKey.isEmpty { return ", together" }
        if note.isUnderway { return ", under way" }
        if note.isPage { return note.isResting ? ", resting" : ", finished" }
        return ", note"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(note.day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()) + kind)
                    .eyebrow()
                Spacer(minLength: 12)
                AreaDots(areas: note.areas)
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if note.isMilestone { MilestoneMark(areas: note.areas) }
                Text(note.text)
                    .font(.lfBodyMedium)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
        }
        .padding(.vertical, 4)
    }
}

/// A note, word for word, and the parts of life it's about.
struct NoteView: View {
    let note: Note
    @Environment(\.modelContext) private var context
    @State private var marking = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Text(note.createdAt.formatted(date: .complete, time: .shortened)).eyebrow()
                Text(note.text).font(.lfTitle3).lineSpacing(4).textSelection(.enabled)
                ForEach(note.said) { said in
                    VStack(alignment: .leading, spacing: 8) {
                        Quoted(words: said.asked, note: "Lifeform")
                        Text(said.text).font(.lfBody).lineSpacing(4).textSelection(.enabled)
                    }
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text("What is it about?").font(.lfBodyMedium)
                    AreaPicker(selection: Binding { note.areas } set: {
                        note.areas = $0
                        try? context.save()
                    })
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text("Is there more to it?").font(.lfBodyMedium)
                    Button("Keep going with this") {
                        note.keepGoing()
                        try? context.save()
                    }
                    .buttonStyle(.outline)
                    Text("It gets its own page, and a question to begin.").font(.lfCallout).foregroundStyle(.secondary)
                    if note.jointKey.isEmpty {
                        Button("Mark it as a moment") { marking = true }.buttonStyle(.outline).padding(.top, 6)
                    }
                }
            }
            .column()
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(Paper())
        .navigationTitle(note.createdAt.formatted(.dateTime.month(.abbreviated).day()))
        .sheet(isPresented: $marking) { MarkMilestoneView(note: note) }
    }
}

struct EntryRow: View {
    let entry: Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(entry.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                    .eyebrow()
                Spacer(minLength: 12)
                AreaDots(areas: entry.areas)
            }
            Text(entry.intention.isEmpty ? (entry.answers.first?.text ?? "—") : entry.intention)
                .font(.lfBodyMedium)
                .lineLimit(2)
            HStack(spacing: 6) {
                ForEach(entry.answers, id: \.principleID) { answer in
                    CapsuleTag(text: answer.principleTitle)
                }
            }
            .lineLimit(1)
        }
        .padding(.vertical, 4)
    }
}

struct EntryDetailView: View {
    let entry: Entry
    @State private var lookingBack = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Text(entry.date.formatted(date: .complete, time: .shortened))
                    .eyebrow()

                ForEach(entry.answers, id: \.principleID) { answer in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(answer.principleTitle)
                            .eyebrow()
                        Text(answer.question)
                            .font(.lfBodyMedium)
                        Text(answer.text.isEmpty ? "A quiet moment." : answer.text)
                            .font(.lfBody)
                            .lineSpacing(4)
                            .foregroundStyle(answer.text.isEmpty ? .secondary : .primary)
                            .textSelection(.enabled)
                    }
                }

                if !entry.intention.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Intention")
                            .eyebrow()
                        Text("“\(entry.intention)”")
                            .font(.lfTitle3)
                            .lineSpacing(3)
                            .textSelection(.enabled)
                    }
                }

                lookBack

                Text("\(max(1, entry.durationSeconds / 60)) min of practice")
                    .font(.lfCaption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: 640, alignment: .leading)
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(Paper())
        .navigationTitle(entry.date.formatted(.dateTime.month(.abbreviated).day()))
        .sheet(isPresented: $lookingBack) { CloseView(entry: entry, isPast: true) }
    }

    @ViewBuilder
    private var lookBack: some View {
        if entry.isClosed {
            VStack(alignment: .leading, spacing: 18) {
                Text("How it went").eyebrow()
                if let carried = entry.carried { said("Did you carry it?", carried.title) }
                if !entry.areas.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("What did it touch?").font(.lfBodyMedium)
                        WrapLayout(spacing: 18) {
                            ForEach(entry.areas, id: \.self) { AreaName(area: $0) }
                        }
                    }
                }
                if !entry.gave.isEmpty { said("What gave you energy?", entry.gave) }
                if !entry.drained.isEmpty { said("What drained it?", entry.drained) }
                Button("Edit") { lookingBack = true }.buttonStyle(.outline)
            }
        } else {
            Button("Say how it went") { lookingBack = true }.buttonStyle(.outline)
        }
    }

    private func said(_ question: String, _ answer: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(question).font(.lfBodyMedium)
            Text(answer).font(.lfBody).lineSpacing(4).textSelection(.enabled)
        }
    }
}
