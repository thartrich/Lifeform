import SwiftUI

/// Every principle, to open, reword, add to or reorder.
struct PrincipleListView: View {
    @Environment(\.principleStore) private var store

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if store.all.isEmpty {
                    Text("Nothing here yet. Write the first one in your own words.")
                        .font(.lfBody)
                        .foregroundStyle(.secondary)
                } else {
                    PrincipleRows()
                }
                NavigationLink("Add a principle") { PrincipleEditView(principle: nil) }
                    .buttonStyle(.outline)
                Text("Past entries keep the wording they were written with.")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
            }
            .column()
        }
        .modifier(SettingsWindowBar { EmptyView() })
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(Paper())
        .navigationTitle("Principles")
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
    case edit(Principle)
    case list

    var id: String {
        switch self {
        case .add: "add"
        case .edit(let principle): principle.id
        case .list: "list"
        }
    }
}

/// Adds, edits or lists principles over another screen.
struct PrincipleSheetView: View {
    let sheet: PrincipleSheet
    var onSave: (Principle) -> Void = { _ in }

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                switch sheet {
                case .add: PrincipleEditView(principle: nil, onSave: onSave)
                case .edit(let principle): PrincipleEditView(principle: principle, onSave: onSave)
                case .list: PrincipleListView()
                }
            }
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isList ? "Done" : "Cancel") { dismiss() }
                }
            }
        }
        .tint(Theme.tealLabel)
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 520)
        #endif
    }

    private var isList: Bool {
        if case .list = sheet { true } else { false }
    }
}

/// Which principle a commitment serves: one of the person's own, or a new one
/// written on the spot.
struct ServesPicker: View {
    @Binding var principleID: String

    @Environment(\.principleStore) private var store
    @State private var sheet: PrincipleSheet?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Which principle does it serve?").font(.lfBodyMedium)
            if store.all.isEmpty {
                Button("Write a principle") { sheet = .add }
                    .buttonStyle(.outline)
            } else {
                Menu {
                    Picker("Which principle does it serve?", selection: $principleID) {
                        ForEach(store.all) { Text($0.title).tag($0.id) }
                        Text("None for now").tag("")
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                    Divider()
                    Button("Write a new one…") { sheet = .add }
                    Button("Edit principles…") { sheet = .list }
                } label: {
                    HStack {
                        Text(store.principle(id: principleID)?.title ?? "Choose")
                        Spacer(minLength: 12)
                        Image(systemName: "chevron.up.chevron.down").font(.lfCaption)
                    }
                    .foregroundStyle(Theme.ink)
                    .padding(14)
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.line, lineWidth: 1))
                    .contentShape(RoundedRectangle(cornerRadius: 14))
                }
                .menuStyle(.button)
                .menuIndicator(.hidden)
                .buttonStyle(.plain)
            }
        }
        .sheet(item: $sheet) { sheet in
            PrincipleSheetView(sheet: sheet) { principleID = $0.id }
        }
    }
}

struct PrincipleEditView: View {
    /// nil when adding a new one.
    let principle: Principle?
    let onSave: (Principle) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.inSettingsWindow) private var inSettingsWindow
    @Environment(\.principleStore) private var store
    @State private var title: String
    @State private var note: String
    @State private var line: String
    @State private var questions: [String]
    @State private var confirmRemove = false

    init(principle: Principle?, onSave: @escaping (Principle) -> Void = { _ in }) {
        self.principle = principle
        self.onSave = onSave
        _title = State(initialValue: principle?.title ?? "")
        _line = State(initialValue: principle?.line ?? "")
        _note = State(initialValue: principle?.note ?? "")
        _questions = State(initialValue: principle?.questions ?? [""])
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                LineField(label: "Name", prompt: "A few words", text: $title)
                LineField(label: "The line you live by", prompt: "In your own words", text: $line)
                LineField(label: "Where it comes from", prompt: "Optional. Shown when you practice it", text: $note)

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
        .modifier(SettingsWindowBar {
            Button("Save", action: save)
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .tint(Theme.teal)
                .disabled(title.trimmed.isEmpty)
        })
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(Paper())
        .navigationTitle(principle == nil ? "New principle" : "Principle")
        .toolbar {
            if !inSettingsWindow {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).tint(Theme.teal).disabled(title.trimmed.isEmpty)
                }
            }
        }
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
        onSave(saved)
        dismiss()
    }
}
