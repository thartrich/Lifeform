import SwiftUI
#if os(iOS)
import UIKit
#endif

/// The whole of Lifeform while people take turns. It shows only the joint
/// page: no sidebar, no tabs and no way back except the one that asks for the
/// owner.
struct SittingView: View {
    @State private var together = Together.shared
    @State private var dictation = Dictation()
    @State private var again: AskAgain = .week
    @State private var showsCare = false
    @State private var stayedLocked = false
    @State private var isOpening = false
    @Environment(\.undoManager) private var undoManager

    private var sitting: Sitting? { together.sitting }
    private var page: JointPage? { together.sittingPage }
    private var owner: String { sitting?.owner ?? "" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) { content }
                .frame(maxWidth: 600, alignment: .leading)
                .padding(24)
                .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaBar(edge: .top) { bar }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .scrollEdgeEffectStyle(.soft, for: .bottom)
        .background(Paper())
        .tint(Theme.tealLabel)
        .navigationTitle("Lifeform")
        #if os(macOS)
        .background(NativeWindowAnimation())
        .frame(minWidth: MacWindow.minWidth, minHeight: MacWindow.minHeight - MacWindow.titleBar)
        #endif
        .onAppear { Appearance.saved.apply() }
        // Undo mustn't bring back what the last person typed.
        .onChange(of: turn) {
            dictation.release()
            undoManager?.removeAllActions()
            showsCare = false
            stayedLocked = false
        }
        .onDisappear { dictation.release() }
    }

    /// Changes with the person, the question and the step.
    private var turn: String {
        "\(sitting?.stage.rawValue ?? "") \(sitting?.waiting.first ?? "") \(sitting?.question ?? 0)"
    }

    // MARK: The way back

    private var bar: some View {
        HStack(spacing: 12) {
            Button(action: open) {
                Label(backTitle, systemImage: sitting?.isPassed == true ? "lock" : "chevron.left")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(Theme.tealLabel)
            .disabled(isOpening)
            Spacer(minLength: 0)
            if stayedLocked { Text("Still locked").font(.lfCallout).foregroundStyle(.secondary) }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
    }

    private var backTitle: String {
        guard sitting?.isPassed == true else { return "Leave for now" }
        return owner.isEmpty || owner == "Me" ? "Back to the rest of Lifeform" : "Back to \(owner)'s Lifeform"
    }

    private func open() {
        dictation.release()
        isOpening = true
        Task {
            stayedLocked = await !together.leave()
            isOpening = false
        }
    }

    private var openButton: some View {
        VStack(alignment: .leading, spacing: 10) {
            if DeviceLock.isSet {
                Label("Opens with Face ID, Touch ID or the passcode for this device", systemImage: "lock")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
            }
            StepButtons { Button(backTitle, action: open).buttonStyle(.ink).disabled(isOpening) }
        }
    }

    // MARK: Each step

    @ViewBuilder
    private var content: some View {
        switch sitting?.stage {
        case .declined: declined
        case .left: left
        case .handOver: if let page, let holder = together.holder { handOver(page, holder) } else { nothing }
        case .ask: if let page, let holder = together.holder { ask(page, holder) } else { nothing }
        case .steppingOut: if let page, let holder = together.holder { steppingOut(page, holder) } else { nothing }
        case .see: if let page { see(page) } else { nothing }
        case .line: if let page { line(page) } else { nothing }
        case .kept: if let page { kept(page) } else { nothing }
        case .leftOpen, nil: if let page { leftOpen(page) } else { nothing }
        }
    }

    /// If the page can't be read, the lock still holds.
    private var nothing: some View {
        VStack(alignment: .leading, spacing: 24) {
            title("This turn has ended.")
            openButton
        }
    }

    private func title(_ words: String) -> some View {
        Text(words).font(.lfTitle.weight(.bold)).lineSpacing(4).accessibilityAddTraits(.isHeader)
    }

    private func handOver(_ page: JointPage, _ holder: JointPerson) -> some View {
        let isNew = holder.joinedAt == nil
        let answers = JointQuestions.list(for: page.round).count
        return VStack(alignment: .leading, spacing: 24) {
            heading([holder], "For \(holder.name)")
            title(isNew ? "\(owner) would like to think about “\(page.title)” with you." : "“\(page.title)”, together again")
            if isNew {
                VStack(alignment: .leading, spacing: 14) {
                    point(answers == 1 ? "You'll each answer the same question, then see each other's words."
                                       : "You'll each answer the same \(answers) questions, then see each other's words.")
                    point("What you write is kept on this \(Self.device), under your name. It isn't sent anywhere. \(owner) can read it any time once you've all had a turn.")
                    point("You can leave any question open, or have your words taken out later. You'd ask \(owner) for that.")
                }
                standing(page)
                StepButtons(out: "Not this time") {
                    together.decline()
                } main: {
                    Button("I'm in") { together.takeTurn() }.buttonStyle(.ink)
                }
            } else {
                standing(page)
                StepButtons(out: "Not today") {
                    together.skipTurn()
                } main: {
                    Button("Take my turn") { together.takeTurn() }.buttonStyle(.ink)
                }
                if !holder.isOwner {
                    Button("Step out of this page") { together.change { $0.stage = .steppingOut } }
                        .buttonStyle(.borderless)
                        .foregroundStyle(Theme.tealLabel)
                }
            }
        }
    }

    private static var device: String {
        #if os(macOS)
        "Mac"
        #else
        UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
        #endif
    }

    private func point(_ words: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Circle().fill(Theme.tealLabel).frame(width: 6, height: 6).accessibilityHidden(true)
            Text(words).font(.lfBody).lineSpacing(4)
        }
    }

    /// The line as it is now, for everyone on the page.
    @ViewBuilder
    private func standing(_ page: JointPage) -> some View {
        if let line = together.line(of: page) {
            VStack(alignment: .leading, spacing: 8) {
                Text("“\(line.words)”").font(.lfTitle3).lineSpacing(3)
                Text("What you said together, \(line.keptAt.formatted(.dateTime.month(.wide).day()))")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(SoftFill())
        }
    }

    // MARK: Answering

    @ViewBuilder
    private func ask(_ page: JointPage, _ holder: JointPerson) -> some View {
        let questions = JointQuestions.list(for: page.round)
        let place = sitting?.question ?? 0
        let next = sitting?.waiting.dropFirst().first.flatMap { key in together.people(of: page).first { $0.key == key } }
        heading([holder], "\(holder.name)'s turn", page.title)
        if page.round > 1 { standing(page) }
        if questions.indices.contains(place) {
            Text(questions[place]).font(.lfTitle.weight(.bold)).lineSpacing(4).accessibilityAddTraits(.isHeader)
        }
        if showsCare {
            CareCard { showsCare = false }
            StepButtons {
                Button("Keep them and go on") { together.answer(sitting?.draft ?? "") }
                    .buttonStyle(OutlineButtonStyle(isSmall: true))
            } other: {
                Button("Take these words out") {
                    dictation.release()
                    together.change { $0.draft = "" }
                    showsCare = false
                }
                .buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        }
        AnswerField(text: draft, dictation: dictation, compact: true).id(turn)
        Label("No one sees this until everyone has had a turn.", systemImage: "eye.slash")
            .font(.lfCallout)
            .foregroundStyle(.secondary)
        if holder.isOwner { NoPasscodeNote() }
        StepButtons {
            Button(place + 1 < questions.count ? "Next" : (next.map { "Pass it to \($0.name)" } ?? "Done")) { keep() }
                .buttonStyle(.ink)
                .disabled((sitting?.draft ?? "").trimmed.isEmpty)
        } other: {
            Button("Leave it open") {
                dictation.release()
                together.answer("")
            }
            .buttonStyle(.outline)
        }
        if together.line(of: page) != nil {
            Button("I'd like to open the line again") { withAnimation { together.openLine(of: page) } }
                .buttonStyle(.borderless)
                .foregroundStyle(Theme.tealLabel)
        }
    }

    private var draft: Binding<String> {
        Binding { sitting?.draft ?? "" } set: { words in
            guard words != sitting?.draft else { return }
            together.change { $0.draft = words }
        }
    }

    /// Help comes first, before anyone else can read it.
    private func keep() {
        dictation.release()
        let words = sitting?.draft ?? ""
        if Care.isNeeded(for: words), !showsCare {
            showsCare = true
        } else {
            together.answer(words)
        }
    }

    // MARK: Saying no

    private var declined: some View {
        VStack(alignment: .leading, spacing: 24) {
            title("That's fine. Nothing about you was kept.")
            onward
        }
    }

    private func steppingOut(_ page: JointPage, _ holder: JointPerson) -> some View {
        VStack(alignment: .leading, spacing: 24) {
            heading([holder], "\(holder.name) is stepping out")
            StepOutChoices(page: page, person: holder) { together.stepOutOfTurn(keepsLine: $0) }
            Button("Never mind") { together.takeTurn() }.font(.lfBodyMedium).buttonStyle(.borderless).foregroundStyle(Theme.tealLabel)
        }
    }

    private var left: some View {
        VStack(alignment: .leading, spacing: 24) {
            title("You've stepped out. Your words and your name are gone from the page.")
            onward
        }
    }

    /// On to whoever is still on the page, or back to the owner.
    @ViewBuilder
    private var onward: some View {
        if page == nil {
            Text("You can pass this back now.").font(.lfBody)
            openButton
        } else if let next = together.holder {
            StepButtons { Button("Pass it to \(next.name)") { together.carryOn() }.buttonStyle(.ink) }
        } else {
            StepButtons { Button("See what the others said") { together.carryOn() }.buttonStyle(.ink) }
        }
    }

    // MARK: Together

    @ViewBuilder
    private func see(_ page: JointPage) -> some View {
        heading(together.people(of: page), page.title)
        standing(page)
        JointAnswers(page: page, round: page.round)
        Text(JointQuestions.reading).font(.lfBody).foregroundStyle(.secondary).lineSpacing(3)
        StepButtons(out: together.line(of: page) == nil ? "Leave it open" : "Leave it as it is") {
            together.leaveOpen()
        } main: {
            Button(together.line(of: page) == nil ? "Write a line together" : "Choose a next step, or a new line") { together.writeLine() }
                .buttonStyle(.ink)
        }
    }

    @ViewBuilder
    private func line(_ page: JointPage) -> some View {
        let people = together.people(of: page)
        heading(people, page.title)
        title(people.count == 2 ? "One line you'd both say yes to" : "One line you'd all say yes to")
        LineField(label: "Your line", prompt: "In words that belong to all of you",
                  text: Binding { sitting?.line ?? "" } set: { words in together.change { $0.write(line: words) } })
        LineField(label: "One small step, if there is one", prompt: "Optional",
                  text: Binding { sitting?.step ?? "" } set: { words in together.change { $0.write(step: words) } })
        VStack(alignment: .leading, spacing: 12) {
            WrapLayout(spacing: 8) {
                ForEach(people) { person in
                    let isOn = sitting?.yes.contains(person.key) == true
                    Button(isOn ? "Yes, from \(person.name)" : "\(person.name) says yes",
                           systemImage: isOn ? "checkmark" : "circle") { together.toggleYes(person) }
                        .buttonStyle(ChipStyle(isOn: isOn))
                        .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            .disabled((sitting?.line ?? "").trimmed.isEmpty)
            Text("Each of you taps your own. Changing the words clears every yes.")
                .font(.lfCallout)
                .foregroundStyle(.secondary)
        }
        AskAgainPicker(selection: $again, title: "Come back to it")
        StepButtons(out: "We're not there yet") {
            together.leaveOpen()
        } main: {
            Button("Keep it") { together.keepLine(again: again) }
                .buttonStyle(.ink)
                .disabled(!together.canKeepLine)
        }
    }

    @ViewBuilder
    private func kept(_ page: JointPage) -> some View {
        heading(together.people(of: page), page.title)
        standing(page)
        if let step = together.line(of: page)?.step, !step.isEmpty { Quoted(words: step, note: "Next small step") }
        Text("It's kept. Anyone can open it again.").font(.lfBody)
        openButton
    }

    @ViewBuilder
    private func leftOpen(_ page: JointPage) -> some View {
        heading(together.people(of: page), page.title)
        title(together.line(of: page) == nil ? "Left open, and that's fine." : "Your line stays as it was.")
        Text("Everyone's answers stay on the page, side by side.").font(.lfBody)
        openButton
    }

    private func heading(_ people: [JointPerson], _ words: String, _ detail: String = "") -> some View {
        HStack(spacing: 10) {
            PersonMarks(people: people)
            VStack(alignment: .leading, spacing: 2) {
                Text(words).font(.lfBodyMedium)
                if !detail.isEmpty { Text(detail).font(.lfCallout).foregroundStyle(.secondary) }
            }
        }
    }
}

// MARK: - Shared pieces

/// First letters in circles, all alike. Nobody gets a color or comes first by size.
struct PersonMarks: View {
    let people: [JointPerson]

    var body: some View {
        HStack(spacing: -8) {
            ForEach(people) { person in
                Text(String(person.name.prefix(1)).uppercased())
                    .font(.lfCaption.weight(.bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 30, height: 30)
                    .background(Theme.paper, in: Circle())
                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 1.5))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(people.map(\.name).formatted(.list(type: .and)))
    }
}

/// One round, each question with everyone's words side by side, in the order
/// they took turns.
struct JointAnswers: View {
    let page: JointPage
    let round: Int
    /// On the owner's own copy of the page, words can be taken out.
    var remove: ((JointAnswer) -> Void)?

    private var together: Together { Together.shared }

    var body: some View {
        let answers = together.answers(of: page, round: round)
        let places = Set(answers.map(\.place)).sorted()
        VStack(alignment: .leading, spacing: 22) {
            ForEach(places, id: \.self) { place in
                let said = answers.filter { $0.place == place }
                VStack(alignment: .leading, spacing: 12) {
                    Text(said.first?.question ?? "").font(.lfTitle3.weight(.bold)).lineSpacing(3)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12, alignment: .top)], alignment: .leading, spacing: 12) {
                        ForEach(together.people(of: page)) { person in
                            if let answer = said.first(where: { $0.personKey == person.key }) { card(person, answer) }
                        }
                    }
                }
            }
        }
    }

    private func card(_ person: JointPerson, _ answer: JointAnswer) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                PersonMarks(people: [person])
                Text(person.name).font(.lfBodyMedium)
                Spacer(minLength: 0)
                if let remove, !answer.words.isEmpty {
                    Button("Take out", systemImage: "trash") { remove(answer) }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .font(.lfCallout)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Take out \(person.name)'s answer")
                }
            }
            Text(answer.words.isEmpty ? "Left open" : answer.words)
                .font(.lfBody)
                .lineSpacing(4)
                .foregroundStyle(answer.words.isEmpty ? .secondary : .primary)
                .textSelection(.enabled)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SoftFill())
    }
}

/// What happens to the line when someone goes. Their own words go either way.
struct StepOutChoices: View {
    let page: JointPage
    let person: JointPerson
    let choose: (_ keepsLine: Bool) -> Void

    private var hasLine: Bool { Together.shared.lines(of: page).contains { $0.yes.contains(person.key) } }
    private var others: String {
        Together.shared.people(of: page).filter { $0.key != person.key }.map(\.name).formatted(.list(type: .and))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("\(person.name)'s answers, name and yes are deleted from this page.").font(.lfBody).lineSpacing(4)
            if hasLine {
                Text("What happens to what you wrote together?").font(.lfTitle3.weight(.bold)).lineSpacing(3)
                VStack(spacing: 10) {
                    ChoiceRow(title: "\(others) can keep it", detail: "Without \(person.name)'s name on it", isOn: false) { choose(true) }
                    ChoiceRow(title: "It goes too", detail: "Choose this if \(person.name) isn't here to say", isOn: false) { choose(false) }
                }
            } else {
                StepButtons { Button("Step out") { choose(false) }.buttonStyle(.ink) }
            }
        }
    }
}
