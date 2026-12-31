import SwiftUI

/// Every principle, to open, reword, add to or reorder.
struct PrincipleListView: View {
    @Environment(\.principleStore) private var store

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if store.all.isEmpty {
                    Text("Nothing here yet. Pick a few to start, or find your own words.")
                        .font(.lfBody)
                        .foregroundStyle(.secondary)
                } else {
                    PrincipleRows()
                }
                NavigationLink("Add principles") { PrincipleAddView() }
                    .buttonStyle(.outline)
                Text("Past entries keep the wording they were written with.")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
            }
            .column()
        }
        .modifier(ScreenBars("Principles"))
    }
}

/// Numbered rows that open into the editor.
struct PrincipleRows: View {
    @Environment(\.principleStore) private var store

    var body: some View {
        CardGroup {
            ForEach(store.all) { principle in
                NavigationLink {
                    PrincipleEditView(principle: principle)
                } label: {
                    HStack(spacing: 12) {
                        Text("\(principle.number)")
                            .foregroundStyle(.secondary)
                            .frame(width: 18, alignment: .leading)
                        Text(principle.title)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .font(.lfCaption)
                            .foregroundStyle(.tertiary)
                    }
                    .foregroundStyle(Theme.ink)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("Move up") { store.move(id: principle.id, by: -1) }
                        .disabled(principle.id == store.all.first?.id)
                    Button("Move down") { store.move(id: principle.id, by: 1) }
                        .disabled(principle.id == store.all.last?.id)
                }
            }
        }
    }
}

/// What a principle sheet is showing.
enum PrincipleSheet: Identifiable {
    case add
    /// A new one that begins with a line they already wrote.
    case begin(String)
    case edit(Principle)
    case detail(Principle)
    case list

    var id: String {
        switch self {
        case .add: "add"
        case .begin(let line): "begin " + line
        case .edit(let principle): "edit " + principle.id
        case .detail(let principle): "detail " + principle.id
        case .list: "list"
        }
    }
}

/// Adds, shows, edits or lists principles over another screen.
struct PrincipleSheetView: View {
    let sheet: PrincipleSheet
    var onSave: (Principle) -> Void = { _ in }

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                switch sheet {
                case .add: PrincipleAddView(onSave: onSave)
                case .begin(let line): PrincipleEditView(principle: nil, line: line, onSave: onSave)
                case .edit(let principle): PrincipleEditView(principle: principle, onSave: onSave)
                case .detail(let principle): PrincipleDetailView(id: principle.id)
                case .list: PrincipleListView()
                }
            }
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(onlyShows ? "Done" : "Cancel") { dismiss() }
                }
            }
            #endif
        }
        .environment(\.screenHost, .sheet)
        .tint(Theme.tealLabel)
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 520)
        #endif
    }

    private var onlyShows: Bool {
        switch sheet {
        case .list, .detail: true
        case .add, .begin, .edit: false
        }
    }
}

struct PrincipleEditView: View {
    /// nil when adding a new one.
    let principle: Principle?
    let onSave: (Principle) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.principleStore) private var store
    @State private var title: String
    @State private var note: String
    @State private var line: String
    @State private var questions: [String]
    @State private var pickedIcon: String?
    @State private var iconLoaded = false
    @State private var confirmRemove = false

    init(principle: Principle?, line: String = "", onSave: @escaping (Principle) -> Void = { _ in }) {
        self.principle = principle
        self.onSave = onSave
        _title = State(initialValue: principle?.title ?? "")
        _line = State(initialValue: principle?.line ?? line)
        _note = State(initialValue: principle?.note ?? "")
        _questions = State(initialValue: principle?.questions ?? [""])
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                LineField(label: "Name", prompt: "A few words", text: $title)
                LineField(label: "The line you live by", prompt: "In your own words", text: $line)
                LineField(label: "Where it comes from", prompt: "Optional. Shown when you practice it", text: $note)
                IconPicker(picked: $pickedIcon,
                           suggested: store.suggestedIcon(for: principle?.id, title: title, line: line))

                VStack(alignment: .leading, spacing: 16) {
                    Text("Questions it asks").eyebrow()
                    ForEach(questions.indices, id: \.self) { i in
                        LineField(label: "Question \(i + 1)", prompt: "Optional. Leave empty to remove", text: $questions[i])
                    }
                    Button("Add a question") { questions.append("") }
                        .buttonStyle(.outline)
                }

                if principle != nil {
                    Button("Let this principle go") { confirmRemove = true }
                        .buttonStyle(.plain)
                        .foregroundStyle(Theme.tealLabel)
                }
            }
            .column()
        }
        .onAppear {
            guard !iconLoaded, let principle else { return }
            iconLoaded = true
            pickedIcon = store.pickedIcons[principle.id]
        }
        .modifier(ScreenBars(principle == nil ? "New principle" : "Principle") {
            SaveButton(canSave: !title.trimmed.isEmpty, action: save)
        })
        .confirmationDialog("Let this principle go?", isPresented: $confirmRemove, titleVisibility: .visible) {
            Button("Let it go", role: .destructive) {
                if let principle { store.remove(id: principle.id) }
                dismiss()
            }
        } message: {
            Text("Past entries that mention it stay as they are.")
        }
    }

    private func save() {
        let saved = Principle(
            id: principle?.id ?? UUID().uuidString,
            number: principle?.number ?? store.all.count + 1,
            title: title.trimmed,
            line: line.trimmed,
            note: note.trimmed.isEmpty ? nil : note.trimmed,
            questions: questions.map(\.trimmed).filter { !$0.isEmpty })
        store.save(saved)
        store.pickIcon(pickedIcon, for: saved.id)
        onSave(saved)
        dismiss()
    }
}
