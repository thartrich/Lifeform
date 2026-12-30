import SwiftData
import SwiftUI

/// The season someone is in, its one commitment, and what they live by.
struct SeasonView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Season.startedAt, order: .reverse) private var seasons: [Season]
    @AppStorage(SettingsKey.values) private var values = ""

    @State private var editing: SeasonSheet?
    @State private var confirmEnd = false

    private var season: Season? { seasons.first { $0.endedAt == nil } }
    private var past: [Season] { seasons.filter { $0.endedAt != nil } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    if let season { current(season) } else { noSeason }
                    principles
                    if !past.isEmpty { pastSeasons }
                }
                .column()
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .background(Paper())
            .navigationTitle("Season")
        }
        .sheet(item: $editing) { sheet in
            switch sheet {
            case .new: SeasonEditor(season: nil)
            case .edit: SeasonEditor(season: season)
            case .form: if let season { FormChangeView(season: season) }
            case .values: ValuesEditor()
            }
        }
    }

    private var noSeason: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Name this season.").font(.lfDisplay)
            Text("A season is a time in your life, not a date on the calendar. It holds one commitment.")
                .font(.lfCallout)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
            Button("Begin a season") { editing = .new }
                .buttonStyle(.ink)
        }
    }

    private func current(_ season: Season) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 10) {
                Text(season.title).font(.lfDisplay)
                Text(season.span).font(.lfCallout).foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("Commitment").eyebrow()
                Text(season.commitment.isEmpty ? "Not named yet" : season.commitment)
                    .font(.lfTitle3)
                    .lineSpacing(3)
                    .foregroundStyle(season.commitment.isEmpty ? .secondary : .primary)
                    .textSelection(.enabled)
                let serves = PrincipleStore.shared.principle(id: season.servesPrincipleID)
                if serves != nil || !season.smallest.isEmpty || !season.motive.isEmpty {
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
                if !season.motive.isEmpty { fact("Why I want it", season.motive) }
                if let serves { fact("Serves", serves.title) }
                if !season.smallest.isEmpty { fact("Still counts", season.smallest) }
            }
            .card()

            HStack(spacing: 10) {
                if !season.commitment.isEmpty {
                    Button("Change its form") { editing = .form }.buttonStyle(.outline)
                }
                Button("Edit") { editing = .edit }.buttonStyle(.outline)
            }

            if !season.changes.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    Text("How it has changed").eyebrow()
                    ForEach(season.changes.reversed(), id: \.self) { change in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(change.date.formatted(.dateTime.month(.wide).day()))
                                .font(.lfCaption)
                                .foregroundStyle(.secondary)
                            Text("From “\(change.from)” to “\(change.to)”").font(.lfBody).lineSpacing(3)
                            if !change.reason.isEmpty {
                                Text(change.reason).font(.lfCallout).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            Button("Close this season") { confirmEnd = true }
                .buttonStyle(.plain)
                .font(.lfCallout)
                .foregroundStyle(Theme.tealLabel)
                .confirmationDialog("Close this season?", isPresented: $confirmEnd, titleVisibility: .visible) {
                    Button("Close it") {
                        season.endedAt = Date()
                        try? context.save()
                    }
                } message: {
                    Text("It stays below, with everything you wrote. You can begin the next one whenever you like.")
                }
        }
    }

    private func fact(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).foregroundStyle(.secondary)
            Spacer(minLength: 16)
            Text(value).fontWeight(.medium).multilineTextAlignment(.trailing)
        }
        .font(.lfCallout)
    }

    private var principles: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("What I live by").eyebrow()
            Button { editing = .values } label: {
                Text(values.isEmpty ? "Say what you value, in a sentence or two." : values)
                    .font(.lfBody)
                    .lineSpacing(4)
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(values.isEmpty ? .secondary : .primary)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Edits what you value")
            if PrincipleStore.shared.all.isEmpty {
                NavigationLink("Add principles") { PrincipleAddView() }
                    .buttonStyle(.outline)
            } else {
                PrincipleRows()
                NavigationLink("Edit principles") { PrincipleListView() }
                    .buttonStyle(.outline)
            }
        }
    }

    private var pastSeasons: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Past seasons").eyebrow()
            ForEach(past) { season in
                VStack(alignment: .leading, spacing: 4) {
                    Text(season.title).font(.lfTitle3)
                    if !season.commitment.isEmpty { Text(season.commitment).font(.lfBody) }
                    Text(season.span).font(.lfCaption).foregroundStyle(.secondary)
                }
            }
        }
    }
}

private enum SeasonSheet: String, Identifiable {
    case new, edit, form, values
    var id: String { rawValue }
}

/// What someone is writing before it becomes a season.
struct SeasonDraft {
    var name = ""
    var roughEnd = ""
    var commitment = ""
    var motive = ""
    var smallest = ""
    var servesPrincipleID = ""

    init() {}

    init(_ season: Season) {
        name = season.name
        roughEnd = season.roughEnd
        commitment = season.commitment
        motive = season.motive
        smallest = season.smallest
        servesPrincipleID = season.servesPrincipleID
    }

    var isEmpty: Bool { name.trimmed.isEmpty && commitment.trimmed.isEmpty }

    func apply(to season: Season) {
        season.name = name.trimmed
        season.roughEnd = roughEnd.trimmed
        season.commitment = commitment.trimmed
        season.motive = motive.trimmed
        season.smallest = smallest.trimmed
        season.servesPrincipleID = servesPrincipleID
    }

    func makeSeason() -> Season {
        let season = Season(name: name.trimmed)
        apply(to: season)
        return season
    }
}

/// The questions behind a season. Used at the start and whenever it's edited.
struct SeasonFields: View {
    @Binding var draft: SeasonDraft

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            LineField(label: "What would you call this season?", prompt: "A few words", text: $draft.name)
            LineField(label: "Roughly when might it end?", prompt: "A month or two is precise enough", text: $draft.roughEnd)
            LineField(label: "What one thing will you commit to?", prompt: "In your own words", text: $draft.commitment)
            LineField(label: "What makes you want this?", prompt: "For the doing of it, for what it brings, or both", text: $draft.motive)
            LineField(label: "What's the smallest version that still counts?", prompt: "For the hard days", text: $draft.smallest)
            ServesPicker(principleID: $draft.servesPrincipleID)
        }
    }
}

struct SeasonEditor: View {
    /// nil when beginning a new one.
    let season: Season?

    @Environment(\.modelContext) private var context
    @State private var draft: SeasonDraft

    init(season: Season?) {
        self.season = season
        _draft = State(initialValue: season.map(SeasonDraft.init) ?? SeasonDraft())
    }

    var body: some View {
        EditorSheet(title: season == nil ? "New season" : "Season", canSave: !draft.isEmpty) {
            if let season { draft.apply(to: season) } else { context.insert(draft.makeSeason()) }
            try? context.save()
        } content: {
            SeasonFields(draft: $draft)
        }
    }
}

/// Keep the commitment, change its form.
struct FormChangeView: View {
    let season: Season

    @Environment(\.modelContext) private var context
    @State private var form = ""
    @State private var reason = ""

    var body: some View {
        EditorSheet(title: "Change its form", canSave: !form.trimmed.isEmpty) {
            season.changes.append(FormChange(date: Date(), from: season.commitment, to: form.trimmed, reason: reason.trimmed))
            season.commitment = form.trimmed
            try? context.save()
        } content: {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("For now").eyebrow()
                    Text(season.commitment).font(.lfTitle3).lineSpacing(3)
                }
                if !season.motive.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Why you wanted it").eyebrow()
                        Text(season.motive).font(.lfBody).lineSpacing(3)
                    }
                }
                LineField(label: "What form fits better?", prompt: "In your own words", text: $form)
                LineField(label: "What made you change it?", prompt: "Optional", text: $reason)
            }
        }
    }
}

struct ValuesEditor: View {
    @AppStorage(SettingsKey.values) private var values = ""
    @State private var text = UserDefaults.standard.string(forKey: SettingsKey.values) ?? ""

    var body: some View {
        EditorSheet(title: "What I value", canSave: true) {
            values = text.trimmed
        } content: {
            LineField(label: "What do you value?", prompt: "A sentence or two", text: $text)
        }
    }
}

/// A small sheet with Cancel and Save.
struct EditorSheet<Content: View>: View {
    let title: String
    let canSave: Bool
    let save: () -> Void
    @ViewBuilder let content: Content

    @Environment(\.dismiss) private var dismiss

    init(title: String, canSave: Bool, save: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.title = title
        self.canSave = canSave
        self.save = save
        self.content = content()
    }

    private var form: some View {
        ScrollView {
            content.column()
        }
        .modifier(ScreenBars(title) {
            SaveButton(canSave: canSave) {
                save()
                dismiss()
            }
        })
    }

    var body: some View {
        Group {
            #if os(macOS)
            form
            #else
            NavigationStack {
                form
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { dismiss() }
                        }
                    }
            }
            #endif
        }
        .environment(\.screenHost, .sheet)
        .tint(Theme.tealLabel)
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 520)
        #endif
    }
}
