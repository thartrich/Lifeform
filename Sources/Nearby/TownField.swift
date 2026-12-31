import SwiftUI

/// The town near them, typed and chosen from what Apple Maps finds, or taken
/// from an approximate location. Nothing is looked up until they ask.
struct TownField: View {
    @Binding var town: Town?
    var label = "Town near me"

    @State private var words = ""
    @State private var found: [Town] = []
    @State private var trouble = ""
    @State private var isLooking = false
    @State private var isChanging = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let town, !isChanging {
                Text(label).font(.lfBodyMedium)
                Text(town.name).font(.lfBody)
                HStack(spacing: 18) {
                    Button("Change") { isChanging = true }
                    Button("Remove") { self.town = nil }
                }
                .buttonStyle(.borderless)
                .font(.lfCallout)
                .foregroundStyle(Theme.tealLabel)
            } else {
                Text(label).font(.lfBodyMedium)
                TextField(label, text: $words, prompt: Text("Your town, or one close by"))
                    .textFieldStyle(.plain)
                    .labelsHidden()
                    .font(.lfBody)
                    .submitLabel(.search)
                    .onSubmit { look() }
                    .padding(14)
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.line, lineWidth: 1))
                WrapLayout(spacing: 10) {
                    Button("Find it") { look() }
                        .buttonStyle(OutlineButtonStyle(isSmall: true))
                        .disabled(words.trimmed.isEmpty || isLooking)
                    if TownFinder.canUseLocation {
                        Button("Use my approximate location") { locate() }
                            .buttonStyle(OutlineButtonStyle(isSmall: true))
                            .disabled(isLooking)
                    }
                    if isLooking { ProgressView().controlSize(.small).padding(.vertical, 8) }
                }
                ForEach(found, id: \.self) { choice in
                    ChoiceRow(title: choice.name, isOn: false) { choose(choice) }
                }
                if !trouble.isEmpty { note(trouble) }
            }
            note("Used only when you ask Lifeform to look for places. Apple Maps finds the town, and it's kept in your profile on this device.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func note(_ words: String) -> some View {
        Text(words).font(.lfCallout).foregroundStyle(.secondary).lineSpacing(3)
    }

    private func choose(_ choice: Town) {
        words = ""
        found = []
        trouble = ""
        isChanging = false
        town = choice
    }

    private func look() {
        let name = words.trimmed
        guard !name.isEmpty else { return }
        run { found = try await TownFinder.towns(named: name) }
    }

    private func locate() {
        run { choose(try await TownFinder.townNearHere()) }
    }

    private func run(_ work: @escaping @MainActor () async throws -> Void) {
        guard !isLooking else { return }
        isLooking = true
        found = []
        trouble = ""
        Task { @MainActor in
            do { try await work() } catch { trouble = (error as? TownFinder.Trouble)?.words ?? TownFinder.Trouble.offline.words }
            isLooking = false
        }
    }
}
