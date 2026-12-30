import SwiftUI

/// Words to begin a principle from. Each is only a starting point: the person
/// can say what it means to them, or add a word of their own.
enum PrincipleTheme {
    static let all = ["Honesty", "Presence", "Courage", "Family", "Kindness", "Curiosity",
                      "Craft", "Patience", "Simplicity", "Freedom", "Gratitude", "Health",
                      "Growth", "Service", "Play", "Faith"]
}

/// What someone has picked so far, with their own line for each.
struct PrinciplePicks {
    var names: [String] = []
    var lines: [String: String] = [:]
    /// Names the person typed themselves.
    var added: [String] = []

    var isEmpty: Bool { names.isEmpty }

    /// Saves each one as a principle and returns them.
    @discardableResult
    func save(to store: PrincipleStore) -> [Principle] {
        names.map { name in
            let principle = Principle(id: UUID().uuidString, number: store.all.count + 1, title: name,
                                      line: (lines[name] ?? "").trimmed, note: nil, questions: [])
            store.save(principle)
            return principle
        }
    }
}

/// Tap a few words, then say what each one means to you.
struct PrinciplePicker: View {
    @Binding var picks: PrinciplePicks

    @Environment(\.principleStore) private var store
    @State private var adding = false
    @State private var newName = ""

    /// The words on offer, without the ones already in the person's list.
    private var names: [String] {
        (PrincipleTheme.all + picks.added).filter { name in
            !store.all.contains { $0.title.localizedCaseInsensitiveCompare(name) == .orderedSame }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            WrapLayout(spacing: 8) {
                ForEach(names, id: \.self) { name in
                    let isOn = picks.names.contains(name)
                    Button(name) {
                        if isOn { picks.names.removeAll { $0 == name } } else { picks.names.append(name) }
                    }
                    .buttonStyle(ChipStyle(isOn: isOn))
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
                Button("Your own", systemImage: "plus") {
                    newName = ""
                    adding = true
                }
                .buttonStyle(ChipStyle(isOn: false))
            }
            if !picks.isEmpty {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Say it your way").eyebrow()
                    ForEach(picks.names, id: \.self) { name in
                        LineField(label: name, prompt: "What it means to you. Optional", text: line(for: name))
                    }
                }
            }
        }
        .alert("Add your own", isPresented: $adding) {
            TextField("A few words", text: $newName)
            Button("Cancel", role: .cancel) {}
            Button("Add", action: addOwn)
        }
    }

    private func line(for name: String) -> Binding<String> {
        Binding {
            picks.lines[name] ?? ""
        } set: { text in
            picks.lines[name] = text
        }
    }

    private func addOwn() {
        let typed = newName.trimmed
        guard !typed.isEmpty else { return }
        let known = names.first { $0.localizedCaseInsensitiveCompare(typed) == .orderedSame }
        if known == nil { picks.added.append(typed) }
        let name = known ?? typed
        if !picks.names.contains(name) { picks.names.append(name) }
    }
}

/// Adds principles from words to pick, or with the three questions.
struct PrincipleAddView: View {
    var onSave: (Principle) -> Void = { _ in }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.principleStore) private var store
    @State private var picks = PrinciplePicks()
    @State private var foundOne = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Pick what's true for you.")
                    .font(.lfTitle)
                PrinciplePicker(picks: $picks)
                NavigationLink("Help me find the words") {
                    PrincipleGuideView { principle in
                        onSave(principle)
                        foundOne = true
                    }
                }
                .buttonStyle(.outline)
            }
            .column()
        }
        .modifier(ScreenBars("Add principles") { SaveButton(canSave: !picks.isEmpty, action: save) })
        // Back from the questions with a principle saved, so this is done too.
        .onAppear { if foundOne { dismiss() } }
    }

    private func save() {
        if let first = picks.save(to: store).first { onSave(first) }
        dismiss()
    }
}

/// What someone answers on the way to a principle.
struct PrincipleGuide {
    static let momentQuestion = "When have you felt most like yourself?"
    static let heartQuestion = "What were you holding on to that you wouldn't let go of?"
    static let wordsQuestion = "Can you say it in one line?"

    var moment = ""
    var heart = ""
    var line = ""
    var name = ""
    var question = ""

    var canSave: Bool { !line.trimmed.isEmpty || !name.trimmed.isEmpty }

    /// Saves the principle in the person's words. What they said on the way
    /// there is kept with it, and comes back when they practice it.
    @discardableResult
    func save(to store: PrincipleStore) -> Principle {
        let origin = [moment.trimmed, heart.trimmed].filter { !$0.isEmpty }.joined(separator: "\n")
        let principle = Principle(
            id: UUID().uuidString,
            number: store.all.count + 1,
            title: name.trimmed.isEmpty ? line.trimmed : name.trimmed,
            line: name.trimmed.isEmpty ? "" : line.trimmed,
            note: origin.isEmpty ? nil : origin,
            questions: question.trimmed.isEmpty ? [] : [question.trimmed])
        store.save(principle)
        return principle
    }
}

/// The last step: the person's own line, a name for it and a question.
struct PrincipleWordsFields: View {
    @Binding var guide: PrincipleGuide

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            LineField(label: "The line you live by", prompt: "In your own words", text: $guide.line)
            LineField(label: "What would you call it?", prompt: "A few words", text: $guide.name)
            LineField(label: "What could it ask you on an ordinary day?", prompt: "Optional", text: $guide.question)
        }
    }
}

/// The three questions on one screen, for adding a principle after setup.
struct PrincipleGuideView: View {
    let onSave: (Principle) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.principleStore) private var store
    @State private var guide = PrincipleGuide()
    @State private var dictation = Dictation()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(PrincipleGuide.momentQuestion).font(.lfTitle3).lineSpacing(3)
                    AnswerField(text: $guide.moment, dictation: dictation, compact: true)
                }
                VStack(alignment: .leading, spacing: 14) {
                    Text(PrincipleGuide.heartQuestion).font(.lfTitle3).lineSpacing(3)
                    AnswerField(text: $guide.heart, dictation: dictation, compact: true)
                }
                VStack(alignment: .leading, spacing: 18) {
                    Text(PrincipleGuide.wordsQuestion).font(.lfTitle3).lineSpacing(3)
                    PrincipleWordsFields(guide: $guide)
                }
            }
            .column()
        }
        .modifier(ScreenBars("Find the words") { SaveButton(canSave: guide.canSave, action: save) })
        .onDisappear { dictation.release() }
    }

    private func save() {
        dictation.release()
        onSave(guide.save(to: store))
        dismiss()
    }
}
