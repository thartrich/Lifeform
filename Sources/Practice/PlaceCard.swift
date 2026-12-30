import SwiftData
import SwiftUI

/// What was done with someone's words, and how to take it back.
struct Kept {
    let message: String
    var undo: (() -> Void)?
}

/// Their words, exactly as they said them, and where they could go. Lifeform
/// doesn't answer. Nothing moves until the person says so.
struct PlaceCard: View {
    let note: Note
    let places: [Place]
    let kept: (Kept) -> Void
    let edit: () -> Void
    /// The commitment and the activities open on screens of their own.
    let changeForm: () -> Void
    let start: (Activity) -> Void

    /// Held here so nothing is read from the note once it's gone.
    private let words: String

    @Environment(\.modelContext) private var context
    @State private var place: Place?
    @State private var areas: [String]
    @State private var lineAreas: [String] = []
    @State private var activity: Activity?

    init(note: Note, place: Place?, places: [Place], kept: @escaping (Kept) -> Void, edit: @escaping () -> Void,
         changeForm: @escaping () -> Void, start: @escaping (Activity) -> Void) {
        self.note = note
        self.places = places
        self.kept = kept
        self.edit = edit
        self.changeForm = changeForm
        self.start = start
        words = note.text
        _place = State(initialValue: place)
        _areas = State(initialValue: note.areas)
    }

    private var isReady: Bool {
        switch place {
        case nil: false
        case .note, .form: true
        case .line: !lineAreas.isEmpty
        case .activity: activity != nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("“\(words)”").font(.lfTitle3).lineSpacing(4).textSelection(.enabled)
            Text("Where should this go?").font(.lfCallout).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(places) { option in
                    Rectangle().fill(Theme.line).frame(height: 1)
                    row(option)
                    if place == option { more(option) }
                }
            }
            HStack(spacing: 10) {
                Button(place == .form || place == .activity ? "Open it" : "Keep it", action: keep)
                    .buttonStyle(.ink)
                    .disabled(!isReady)
                Button("Edit", action: edit).buttonStyle(.outline)
                Spacer(minLength: 0)
                Button("Don't keep", action: drop)
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.tealLabel)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Theme.line, lineWidth: 1))
        .shadow(color: .black.opacity(0.08), radius: 14, y: 5)
        .animation(.easeInOut(duration: 0.2), value: place)
    }

    private func row(_ option: Place) -> some View {
        Button { place = option } label: {
            HStack(spacing: 12) {
                Image(systemName: place == option ? "largecircle.fill.circle" : "circle")
                    .font(.lfTitle3)
                    .foregroundStyle(place == option ? Theme.tealLabel : Color.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.title).font(.lfBodyMedium)
                    Text(option.detail).font(.lfCallout).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Theme.ink)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(place == option ? .isSelected : [])
    }

    /// What's left to say about the chosen place.
    @ViewBuilder
    private func more(_ option: Place) -> some View {
        switch option {
        case .note:
            under("What is it about? Leave it open if you like.") { AreaPicker(selection: $areas) }
        case .line:
            under(replaced) { AreaPicker(selection: $lineAreas, isSingle: true) }
        case .activity:
            under(activity?.summary ?? "Which one?") { activityMenu }
        case .form:
            EmptyView()
        }
    }

    private func under<Content: View>(_ text: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            content()
            Text(text).font(.lfCallout).foregroundStyle(.secondary).lineSpacing(3)
        }
        .padding(.bottom, 16)
    }

    private var replaced: String {
        guard let area = lineAreas.first else { return "Which part?" }
        let line = LifeLines.shared.line(for: area).trimmed
        return line.isEmpty ? "It's open for now." : "Replaces “\(line)”"
    }

    private var activityMenu: some View {
        Menu {
            ForEach(Activity.Need.allCases) { need in
                let found = Activity.offered.filter { $0.need == need }
                if !found.isEmpty {
                    Section(need.rawValue) {
                        ForEach(found) { each in
                            Button(each.title, systemImage: each.symbol) { activity = each }
                        }
                    }
                }
            }
        } label: {
            HStack {
                Text(activity?.title ?? "Choose")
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

    // MARK: Keeping

    private func keep() {
        switch place {
        case .note: keepNote()
        case .line: keepLine()
        case .form: changeForm()
        case .activity: if let activity { start(activity) }
        case nil: break
        }
    }

    private func keepNote() {
        note.areas = areas
        note.keptAt = Date()
        try? context.save()
        Reminders.shared.markHere()
        kept(Kept(message: "Kept in your Log.") {
            // It may have been deleted from the Log since.
            guard !note.isDeleted, note.modelContext != nil else { return }
            note.keptAt = nil
            try? context.save()
        })
    }

    private func keepLine() {
        guard let area = lineAreas.first else { return }
        let before = LifeLines.shared.line(for: area)
        LifeLines.shared.set(words, for: area)
        let bringBack = takeAway()
        Reminders.shared.markHere()
        kept(Kept(message: "Now your line for \(AreaStore.shared.name(of: area)).") {
            LifeLines.shared.set(before, for: area)
            bringBack()
        })
    }

    private func drop() {
        kept(Kept(message: "Let go.", undo: takeAway()))
    }

    /// Removes the note and returns the way to have it back.
    private func takeAway() -> () -> Void {
        let words = words
        let date = note.createdAt
        context.delete(note)
        try? context.save()
        return {
            context.insert(Note(words, createdAt: date))
            try? context.save()
        }
    }
}
