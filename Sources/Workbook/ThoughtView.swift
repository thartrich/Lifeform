import SwiftData
import SwiftUI

/// The page of something someone keeps going with, called by their own first
/// words: one small step, and everything they've said on the way to it.
struct ThoughtView: View {
    @Bindable var note: Note

    @Environment(\.modelContext) private var context
    @AppStorage(SettingsKey.nextIntention) private var nextIntention = ""
    @State private var isAsking = false
    @State private var showsCare = false
    @State private var isFinishing = false
    @State private var removing: Said?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        AreaDots(areas: note.areas)
                        Text(note.standing).font(.lfCallout).foregroundStyle(.secondary)
                    }
                    Text(note.text).font(.lfTitle.weight(.bold)).lineSpacing(4).textSelection(.enabled)
                }
                if showsCare { CareCard { showsCare = false } }
                if isAsking {
                    QuestionCard(note: note) { needsCare in
                        isAsking = false
                        showsCare = needsCare
                    }
                } else if note.isUnderway {
                    step
                }
                if !note.said.isEmpty { story }
                about
                next
            }
            .column()
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(Paper())
        .navigationTitle(note.areas.first.map { AreaStore.shared.name(of: $0) } ?? "Under way")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .sheet(isPresented: $isFinishing) { FinishView(note: note) }
        .confirmationDialog("Remove this answer?", isPresented: isRemoving, titleVisibility: .visible, presenting: removing) { answer in
            Button("Remove", role: .destructive) { remove(answer) }
        } message: { _ in
            Text("The rest of the page stays.")
        }
    }

    // MARK: The step

    private var step: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Next small step").eyebrow()
            VStack(alignment: .leading, spacing: 14) {
                Text(note.step.isEmpty ? "Not yet, and that's fine" : note.step)
                    .font(.lfTitle3)
                    .lineSpacing(3)
                    .foregroundStyle(note.step.isEmpty ? .secondary : .primary)
                    .textSelection(.enabled)
                Text(waiting).font(.lfCallout).foregroundStyle(.secondary)
                WrapLayout(spacing: 10) {
                    Button(note.said.isEmpty ? "Begin" : "Pick it up") { isAsking = true }
                        .buttonStyle(InkButtonStyle(isSmall: true))
                    if !note.step.isEmpty {
                        if nextIntention == note.step {
                            Label("Waiting for your next practice", systemImage: "checkmark")
                                .font(.lfCallout)
                                .foregroundStyle(.secondary)
                                .padding(.vertical, 8)
                        } else {
                            Button("Carry it to my next practice") { nextIntention = note.step }
                                .buttonStyle(OutlineButtonStyle(isSmall: true))
                        }
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(SoftFill())
        }
    }

    private var waiting: String {
        guard let day = note.askAt, note.passes < 3 else { return "The next question waits here." }
        if day <= Date() { return "Today has it, or pick it up here." }
        return "Asks again " + day.formatted(.dateTime.weekday(.wide).month(.wide).day())
    }

    // MARK: What they've said

    private var story: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What you've said").eyebrow()
            VStack(alignment: .leading, spacing: 0) {
                ForEach(note.said.reversed()) { answer in
                    line(answer.date, answer.asked, answer.text)
                        .contextMenu {
                            Button("Remove…", systemImage: "trash", role: .destructive) { removing = answer }
                        }
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
                line(note.createdAt, "Your first words", note.text)
            }
        }
    }

    private func line(_ date: Date, _ question: String, _ words: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("\(date.formatted(.dateTime.month(.abbreviated).day())) · \(question)")
                .font(.lfCaption)
                .foregroundStyle(.secondary)
            Text(words).font(.lfBody).lineSpacing(4).textSelection(.enabled)
        }
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var isRemoving: Binding<Bool> {
        Binding { removing != nil } set: { if !$0 { removing = nil } }
    }

    private func remove(_ answer: Said) {
        note.said.removeAll { $0.id == answer.id }
        // What comes next follows from what's left.
        note.pickedQuestion = ""
        note.pickedQuote = ""
        // The step goes with its answer, back to the one before it.
        if answer.ask.isStep, note.step == answer.text {
            note.step = note.said.last { $0.ask.isStep }?.text ?? ""
            if note.step.isEmpty { note.askAt = nil }
        }
        try? context.save()
    }

    // MARK: Its area, and where it could go

    private var about: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Part of").eyebrow()
            AreaPicker(selection: Binding { note.areas } set: {
                note.areas = $0
                try? context.save()
            })
        }
    }

    private var next: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Where it could go").eyebrow()
            CardGroup {
                if note.isUnderway {
                    row("Let it rest", "It stays here, and Today won't bring it up") {
                        note.restingSince = Date()
                        isAsking = false
                    }
                    row("Finish it", "Say what you want to remember, if you like") { isFinishing = true }
                } else {
                    row("Pick it up again", "Back under way, with everything you've said") { note.keepGoing() }
                }
                if note.said.isEmpty {
                    row("Keep it as just a note", "In your Log, with no questions") { note.stopBeingPage() }
                }
            }
        }
    }

    private func row(_ title: String, _ detail: String, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation { action() }
            try? context.save()
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.lfBodyMedium)
                    Text(detail).font(.lfCallout).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.lfCaption).foregroundStyle(.secondary)
            }
            .foregroundStyle(Theme.ink)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The last question, which can be left empty.
private struct FinishView: View {
    let note: Note
    @Environment(\.modelContext) private var context
    @State private var words = ""

    var body: some View {
        EditorSheet(title: "Finish it", canSave: true) {
            if !words.trimmed.isEmpty {
                note.answer(words.trimmed, to: .remember, question: Ask.remember.questions[0], again: .never)
            }
            note.askAt = nil
            note.finishedAt = Date()
            try? context.save()
        } content: {
            VStack(alignment: .leading, spacing: 24) {
                Text(note.text).font(.lfTitle3).lineSpacing(3)
                LineField(label: Ask.remember.questions[0], prompt: "Optional", text: $words)
            }
        }
    }
}

/// A page in a list: its first words and its step.
struct ThoughtRow: View {
    let note: Note

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text(note.text).font(.lfTitle3).lineSpacing(3).lineLimit(3)
                Text(note.isResting ? note.standing : (note.step.isEmpty ? "The next question waits here" : "Next: \(note.step)"))
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.lfCaption).foregroundStyle(.secondary)
        }
        .foregroundStyle(Theme.ink)
        .padding(18)
        .modifier(SoftFill())
        .contentShape(RoundedRectangle(cornerRadius: 18))
    }
}
