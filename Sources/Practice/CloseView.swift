import SwiftData
import SwiftUI

/// The look back. The person says whether they carried it and what gave or
/// drained energy. The app keeps it, with no verdict.
struct CloseView: View {
    let entry: Entry
    /// An older entry keeps neutral wording, whatever today's rhythm is.
    var isPast = false

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @AppStorage(SettingsKey.rhythm) private var rhythm: Rhythm = .daily
    @Query(sort: \Season.startedAt, order: .reverse) private var seasons: [Season]
    @Query private var notes: [Note]

    @State private var carried: Carried? = nil
    @State private var areas: [String] = []
    @State private var gave = ""
    @State private var drained = ""
    @State private var dictation = Dictation()

    private var title: String { isPast ? "How it went" : rhythm.closeTitle }

    var body: some View {
        ZStack {
            Paper()
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        VStack(alignment: .leading, spacing: 14) {
                            Text(title).eyebrow()
                            Text(entry.intention.isEmpty ? "How did it go?" : "“\(entry.intention)”")
                                .font(.lfTitle)
                                .lineSpacing(4)
                        }

                        if !entry.intention.isEmpty {
                            question("Did you carry it?") {
                                HStack(spacing: 8) {
                                    ForEach(Carried.allCases) { choice in
                                        Button(choice.title) { carried = carried == choice ? nil : choice }
                                            .buttonStyle(ChipStyle(isOn: carried == choice))
                                            .accessibilityAddTraits(carried == choice ? .isSelected : [])
                                    }
                                }
                            }
                        }
                        question("What did it touch?") { AreaPicker(selection: $areas, first: seasonAreas) }
                        question("What gave you energy?") {
                            AnswerField(text: $gave, dictation: dictation, compact: true)
                        }
                        question("What drained it?") {
                            AnswerField(text: $drained, dictation: dictation, compact: true)
                        }
                    }
                    .frame(maxWidth: 560, alignment: .leading)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity)
                }
                .scrollDismissesKeyboard(.interactively)
                .safeAreaBar(edge: .top) { topBar }
                .safeAreaBar(edge: .bottom) { bottomBar }
                .scrollEdgeEffectStyle(.soft, for: .top)
                .scrollEdgeEffectStyle(.soft, for: .bottom)
            }
        }
        .tint(Theme.tealLabel)
        .onAppear {
            carried = entry.carried
            areas = entry.areas
            gave = entry.gave
            drained = entry.drained
        }
        .onDisappear { dictation.release() }
        #if os(macOS)
        .frame(minWidth: 560, minHeight: 560)
        #endif
    }

    /// The areas of the season the entry belongs to come first.
    private var seasonAreas: [String] {
        seasons.first { $0.startedAt <= entry.date && ($0.endedAt ?? .distantFuture) >= entry.date }?.areas ?? []
    }

    private var topBar: some View {
        HStack {
            Button("Close", systemImage: "xmark") { dismiss() }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
            Spacer()
        }
        .padding()
    }

    private var bottomBar: some View {
        HStack {
            Button("Skip") { dismiss() }
                .buttonStyle(.borderless)
                .foregroundStyle(Theme.tealLabel)
            Spacer()
            Button(isPast || rhythm == .own ? "Keep it" : title, action: finish)
                .buttonStyle(.ink)
        }
        .padding()
    }

    private func question<Content: View>(_ text: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(text).font(.lfBodyMedium)
            content()
        }
    }

    private func finish() {
        dictation.release()
        entry.carried = carried
        entry.areas = areas
        entry.gave = gave.trimmed
        entry.drained = drained.trimmed
        if entry.closedAt == nil { entry.closedAt = Date() }
        // A step that was carried hears how it went.
        if let carried, !entry.pageKey.isEmpty {
            notes.first { $0.isPage && $0.key == entry.pageKey }?.carried(carried.title, on: entry.date)
        }
        try? context.save()
        if !isPast { Reminders.shared.markClosed() }
        dismiss()
    }
}

/// Finds the entry being lived now, for a reminder tap or the menu bar.
struct CurrentCloseView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Entry.date, order: .reverse) private var entries: [Entry]
    @AppStorage(SettingsKey.rhythm) private var rhythm: Rhythm = .daily

    /// Held on to once found, so closing it doesn't swap the screen away.
    @State private var entry: Entry? = nil

    var body: some View {
        Group {
            if let entry {
                CloseView(entry: entry)
            } else {
                ZStack {
                    Paper()
                    VStack(spacing: 20) {
                        Text("Nothing to look back on yet.").font(.lfTitle3)
                        Button("Done") { dismiss() }.buttonStyle(.ink)
                    }
                }
                #if os(macOS)
                .frame(minWidth: 420, minHeight: 280)
                #endif
            }
        }
        .onAppear { if entry == nil { entry = rhythm.current(in: entries) } }
    }
}
