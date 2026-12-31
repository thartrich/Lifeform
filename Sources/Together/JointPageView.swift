import SwiftData
import SwiftUI

/// A joint page as its owner sees it: the line, the step, and what each person
/// said. What only the owner sees is marked as theirs.
struct JointPageView: View {
    let pageKey: String

    @Environment(\.modelContext) private var context
    @State private var together = Together.shared
    @State private var isAdding = false
    @State private var newName = ""
    @State private var steppingOut: JointPerson?
    @State private var removing: JointAnswer?
    @State private var isDeleting = false
    @State private var isWriting = false
    @State private var promising: Note?

    var body: some View {
        if let page = together.page(pageKey) {
            content(page)
        } else {
            ScrollView { Text("This page isn't here anymore.").foregroundStyle(.secondary).column() }
                .scrollEdgeEffectStyle(.soft, for: .top)
                .background(Paper())
        }
    }

    private func content(_ page: JointPage) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                header(page)
                if page.isRoundOpen { unfinished(page) } else { line(page) }
                answers(page)
                earlier(page)
                about(page)
                next(page)
            }
            .column()
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(Paper())
        .navigationTitle("Together")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .alert("Add someone", isPresented: $isAdding) {
            TextField("Name", text: $newName)
            Button("Cancel", role: .cancel) {}
            Button("Add") { together.add(newName, to: page) }
        } message: {
            Text("When you're together, they'll see the line and take a turn. They won't be shown the earlier answers.")
        }
        .sheet(item: $steppingOut) { StepOutView(page: page, person: $0) }
        .sheet(isPresented: $isWriting) { OwnLineView(areas: together.areas(of: page)) }
        .sheet(item: $promising) { PromiseView(note: $0, season: openSeason) }
        .confirmationDialog("Take out this answer?", isPresented: isRemoving, titleVisibility: .visible, presenting: removing) { answer in
            Button("Take it out", role: .destructive) { together.remove(answer) }
        } message: { _ in
            Text("The words are deleted. The page will say it was left open.")
        }
        .confirmationDialog("Delete this page?", isPresented: $isDeleting, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { together.delete(page) }
        } message: {
            Text("Everyone's words on it will be gone, with the line you wrote together.")
        }
    }

    // MARK: The page

    private func header(_ page: JointPage) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                AreaDots(areas: together.areas(of: page))
                Text(standing(page)).font(.lfCallout).foregroundStyle(.secondary)
            }
            Text(page.title).font(.lfTitle.weight(.bold)).lineSpacing(4).textSelection(.enabled)
            HStack(spacing: 10) {
                PersonMarks(people: together.people(of: page))
                Text("You and \(together.others(on: page))").font(.lfCallout).foregroundStyle(.secondary)
            }
        }
    }

    private func standing(_ page: JointPage) -> String {
        func since(_ words: String, _ date: Date) -> String { "\(words) \(date.formatted(.dateTime.month(.wide).day()))" }
        if let date = page.finishedAt { return since("Finished", date) }
        if let date = together.side(of: page)?.restingSince { return since("Resting since", date) }
        return since("Under way since", page.createdAt)
    }

    private func names(_ people: [JointPerson]) -> String { people.map(\.name).formatted(.list(type: .and)) }

    /// Who has answered isn't what they said, and only the owner's own words
    /// show before everyone is done.
    private func unfinished(_ page: JointPage) -> some View {
        let waiting = together.waiting(on: page)
        return VStack(alignment: .leading, spacing: 14) {
            Text(waiting.isEmpty ? "Everyone has had a turn. See the answers when you're together."
                                 : "Waiting for \(names(waiting)). Everyone's words show once you've all had a turn.")
                .font(.lfTitle3)
                .lineSpacing(3)
            NoPasscodeNote()
            Button("Carry on together") { together.begin(page) }.buttonStyle(InkButtonStyle(isSmall: true))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SoftFill())
    }

    @ViewBuilder
    private func line(_ page: JointPage) -> some View {
        let line = together.line(of: page)
        let wasOpened = line == nil && !together.lines(of: page).isEmpty
        VStack(alignment: .leading, spacing: 12) {
            Text(line != nil ? "What you said together" : (wasOpened ? "Open again" : "Left open")).eyebrow()
            VStack(alignment: .leading, spacing: 14) {
                Text(line?.words ?? "No line right now").font(.lfTitle3).lineSpacing(3)
                    .foregroundStyle(line == nil ? .secondary : .primary)
                    .textSelection(.enabled)
                Text(line.map { agreed($0, page) }
                     ?? (wasOpened ? "Someone wanted another look. It doesn't have to be explained."
                                   : "Everyone's answers stay here. Try a line another day, or don't."))
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                NoPasscodeNote()
                WrapLayout(spacing: 10) {
                    if line != nil {
                        Button("Pick it up together") { together.begin(page) }.buttonStyle(InkButtonStyle(isSmall: true))
                        Button("Open it again") { withAnimation { together.openLine(of: page) } }.buttonStyle(OutlineButtonStyle(isSmall: true))
                    } else {
                        Button("Look at it together") { together.look(page) }.buttonStyle(InkButtonStyle(isSmall: true))
                        Button("Take another turn each") { together.begin(page) }.buttonStyle(OutlineButtonStyle(isSmall: true))
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(SoftFill())
        }
        if let line {
            VStack(alignment: .leading, spacing: 10) {
                Text("Next small step").eyebrow()
                Text(line.step.isEmpty ? "None yet" : line.step).font(.lfTitle3).lineSpacing(3)
                    .foregroundStyle(line.step.isEmpty ? .secondary : .primary)
                if let day = together.side(of: page)?.askAt {
                    Text(day <= Date() ? "Today has it" : "Comes back on Today on \(day.formatted(.dateTime.weekday(.wide).month(.wide).day()))")
                        .font(.lfCallout)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func agreed(_ line: JointLine, _ page: JointPage) -> String {
        "\(names(together.people(of: page).filter { line.yes.contains($0.key) })) said yes on \(line.keptAt.formatted(.dateTime.month(.wide).day()))"
    }

    @ViewBuilder
    private func answers(_ page: JointPage) -> some View {
        let last = page.isRoundOpen ? page.round - 1 : page.round
        if page.isRoundOpen, let owner = together.people(of: page).first(where: \.isOwner) {
            let mine = together.answers(of: owner, round: page.round).filter { !$0.words.isEmpty }
            if !mine.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("What you've said so far").eyebrow()
                    ForEach(mine) { Quoted(words: $0.words, note: $0.question) }
                }
            }
        }
        if last >= 1 {
            VStack(alignment: .leading, spacing: 28) {
                Text("What each of you said").eyebrow()
                ForEach((1...last).reversed(), id: \.self) { round in
                    VStack(alignment: .leading, spacing: 12) {
                        if let date = together.answers(of: page, round: round).last?.date {
                            Text(date.formatted(.dateTime.month(.wide).day())).font(.lfCallout).foregroundStyle(.secondary)
                        }
                        JointAnswers(page: page, round: round) { removing = $0 }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func earlier(_ page: JointPage) -> some View {
        let opened = together.lines(of: page).filter { $0.openedAt != nil }
        if !opened.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Lines before").eyebrow()
                ForEach(opened.reversed()) { line in
                    Quoted(words: line.words, note: line.keptAt.formatted(.dateTime.month(.wide).day()))
                }
            }
        }
    }

    // MARK: Only the owner's

    private func about(_ page: JointPage) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Part of your life").eyebrow()
            AreaPicker(selection: Binding { together.areas(of: page) } set: { together.setAreas($0, of: page) })
            Text("Only you see this. It isn't on the page the others see.").font(.lfCallout).foregroundStyle(.secondary)
        }
    }

    private func next(_ page: JointPage) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Where it could go").eyebrow()
            CardGroup {
                row("Keep a line of your own", "A private page only you see") { isWriting = true }
                if together.isUnderway(page) {
                    row("Make it part of my season", "In your words. No one else sees it here") { promise(page) }
                    if !page.isRoundOpen, together.people(of: page).count <= Together.limit {
                        row("Add someone", "They see the line, and none of the earlier answers") {
                            newName = ""
                            isAdding = true
                        }
                    }
                }
                Menu {
                    ForEach(together.people(of: page).filter { !$0.isOwner }) { person in
                        Button(person.name) { steppingOut = person }
                    }
                } label: {
                    label("Someone is stepping out", "Their words go with them", symbol: "chevron.up.chevron.down")
                }
                .menuStyle(.button)
                .menuIndicator(.hidden)
                .buttonStyle(.plain)
                if together.isUnderway(page) {
                    row("Let it rest", "It stays here, and Today won't bring it up") { together.rest(page) }
                    row("Finish it", "Everything on it stays") { together.finish(page) }
                } else {
                    row("Bring it back", "Under way again, with everything on it") { together.pickUp(page) }
                }
                row("Delete it", "Everyone's words go too") { isDeleting = true }
            }
        }
    }

    private var openSeason: Season? { Reminders.shared.openSeason }

    /// Starts from the owner's own answers. The commitment is theirs to write.
    private func promise(_ page: JointPage) {
        guard let owner = together.people(of: page).first(where: \.isOwner) else { return }
        let note = Note("")
        note.areas = together.areas(of: page)
        note.said = (1...max(1, page.round)).flatMap { together.answers(of: owner, round: $0) }
            .filter { !$0.words.isEmpty }
            .map { Said(date: $0.date, ask: JointQuestions.ask(round: $0.round, place: $0.place), question: $0.question, text: $0.words) }
        promising = note
    }

    private var isRemoving: Binding<Bool> {
        Binding { removing != nil } set: { if !$0 { removing = nil } }
    }

    private func row(_ title: String, _ detail: String, action: @escaping () -> Void) -> some View {
        Button { withAnimation { action() } } label: { label(title, detail) }.buttonStyle(.plain)
    }

    private func label(_ title: String, _ detail: String, symbol: String = "chevron.right") -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.lfBodyMedium)
                Text(detail).font(.lfCallout).foregroundStyle(.secondary).multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            Image(systemName: symbol).font(.lfCaption).foregroundStyle(.secondary)
        }
        .foregroundStyle(Theme.ink)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

/// When someone asks to be taken off the page, with or without them there.
private struct StepOutView: View {
    let page: JointPage
    let person: JointPerson
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Group {
            #if os(macOS)
            form
            #else
            NavigationStack { form.navigationBarTitleDisplayMode(.inline) }
            #endif
        }
        .environment(\.screenHost, .sheet)
        .tint(Theme.tealLabel)
        #if os(macOS)
        .frame(width: 520, height: 440)
        #endif
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                StepOutChoices(page: page, person: person) { keepsLine in
                    let became = Together.shared.stepOut(person, of: page, keepsLine: keepsLine)
                    dismiss()
                    if let became { AppState.shared.openPage(key: became) }
                }
                if Together.shared.people(of: page).count == 2 {
                    Text("With no one else on it, the page becomes your own.").font(.lfCallout).foregroundStyle(.secondary)
                }
            }
            .column()
        }
        .modifier(ScreenBars("\(person.name) is stepping out", leave: "Cancel"))
        #if os(iOS)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        #endif
    }
}

/// A private page that starts from the owner's own words.
private struct OwnLineView: View {
    let areas: [String]
    @Environment(\.modelContext) private var context
    @State private var words = ""

    var body: some View {
        EditorSheet(title: "A line of your own", canSave: !words.trimmed.isEmpty) {
            let note = Note(words.trimmed)
            note.areas = areas
            note.keepGoing()
            context.insert(note)
            try? context.save()
        } content: {
            VStack(alignment: .leading, spacing: 18) {
                LineField(label: "What's yours in this?", prompt: "Only you see it", text: $words)
                Text("It gets a page of its own, apart from this one.").font(.lfCallout).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Starting one

/// Names what it's about and who it's with. Nothing already written comes along
/// unless it's typed here.
struct NewJointView: View {
    /// Their first words on the page it starts from, if it does.
    let offered: String
    let made: (JointPage) -> Void

    @State private var title = ""
    @State private var names = [""]
    @State private var owner = ProfileStore.shared.name
    @State private var areas: [String]

    init(areas: [String], offered: String = "", made: @escaping (JointPage) -> Void) {
        self.offered = offered
        self.made = made
        _areas = State(initialValue: areas)
    }

    private var others: [String] { names.map(\.trimmed).filter { !$0.isEmpty } }

    var body: some View {
        EditorSheet(title: "Design something together", saveTitle: "Start when we're together",
                    canSave: !title.trimmed.isEmpty && !others.isEmpty && !owner.trimmed.isEmpty) {
            if let page = Together.shared.start(title: title, owner: owner, names: names, areas: areas) { made(page) }
        } content: {
            VStack(alignment: .leading, spacing: 26) {
                Text("One page, with someone in your life. The rest of your Lifeform stays yours.").font(.lfBody).lineSpacing(4)
                VStack(alignment: .leading, spacing: 10) {
                    LineField(label: "What's it about?", prompt: "Our Sundays", text: $title)
                    if !offered.isEmpty, title.isEmpty {
                        Button("Use “\(offered)”") { title = offered }
                            .buttonStyle(.borderless)
                            .foregroundStyle(Theme.tealLabel)
                            .lineLimit(2)
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(names.indices, id: \.self) { index in
                        LineField(label: index == 0 ? "Who with?" : "And", prompt: "Name", text: $names[index])
                    }
                    if names.count < Together.limit {
                        Button("Add another person") { names.append("") }
                            .buttonStyle(.borderless)
                            .foregroundStyle(Theme.tealLabel)
                    }
                }
                if ProfileStore.shared.name.isEmpty {
                    LineField(label: "Your name", prompt: "How they know you", text: $owner)
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text("Which part of your life is it?").font(.lfBodyMedium)
                    AreaPicker(selection: $areas)
                    Text("Only you see this. Leave it open if you like.").font(.lfCallout).foregroundStyle(.secondary)
                }
                Label("Nothing is sent to anyone. You'll pass this device between you when you're together.", systemImage: "info.circle")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
                NoPasscodeNote()
            }
        }
    }
}

/// Opens the sheet, and starts the first turn once the sheet has gone, so
/// nothing is left on top of it.
struct DesignTogether: ViewModifier {
    @Binding var isPresented: Bool
    let areas: [String]
    var offered = ""

    @State private var made: JointPage?

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented) {
            if let page = made {
                made = nil
                Together.shared.begin(page)
            }
        } content: {
            NewJointView(areas: areas, offered: offered) { made = $0 }
        }
    }
}

// MARK: - Elsewhere in the app

/// A joint page in a list.
struct JointRow: View {
    let page: JointPage

    var body: some View {
        let together = Together.shared
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    PersonMarks(people: together.people(of: page))
                    Text("With \(together.others(on: page))").font(.lfCallout).foregroundStyle(.secondary)
                }
                Text(page.title).font(.lfTitle3).lineSpacing(3).lineLimit(3)
                Text(detail).font(.lfCallout).foregroundStyle(.secondary).lineLimit(2)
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

    private var detail: String {
        if page.finishedAt != nil { return "Finished" }
        if !Together.shared.isUnderway(page) { return "Resting" }
        if page.isRoundOpen { return "Not everyone has had a turn" }
        return Together.shared.line(of: page)?.words ?? "Left open"
    }
}

/// A joint page on Today, on the day they chose. It shows the step or the
/// line, never what one person said.
struct JointPickUpCard: View {
    let page: JointPage

    var body: some View {
        let together = Together.shared
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                PersonMarks(people: together.people(of: page))
                Text("With \(together.others(on: page))").font(.lfCallout).foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(page.title).font(.lfTitle3).lineSpacing(3)
                if let line = together.line(of: page) {
                    Text(line.step.isEmpty ? line.words : line.step).font(.lfCallout).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 10) {
                Button("Pick it up together") { together.begin(page) }.buttonStyle(OutlineButtonStyle(isSmall: true))
                Button("Not today") { withAnimation { together.pass(page) } }
                    .buttonStyle(.borderless)
                    .font(.lfCallout)
                    .foregroundStyle(Theme.tealLabel)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SoftFill())
    }
}
