import SwiftData
import SwiftUI

/// "How did that feel?" A word or two, or nothing. It's asked in the moment,
/// so it's short, and it can be answered without having done anything.
struct FeelingPrompt: View {
    let season: Season
    let question: String
    /// Called when it's over, with true for words that may mean danger.
    let done: (_ needsCare: Bool) -> Void

    @Environment(\.modelContext) private var context
    @State private var words = ""
    @State private var kept: Felt?
    @State private var dictation = Dictation()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let kept { after(kept) } else { asking }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.easeInOut(duration: 0.25), value: kept)
        .onDisappear { dictation.release() }
    }

    private var asking: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(question).font(.lfTitle3.weight(.bold)).lineSpacing(3).accessibilityAddTraits(.isHeader)
            let own = season.ownFeelings()
            if !own.isEmpty {
                WrapLayout(spacing: 8) {
                    ForEach(own, id: \.self) { word in
                        Button(word) { words = words == word ? "" : word }
                            .buttonStyle(ChipStyle(isOn: words == word))
                            .accessibilityHint("A word you've used before")
                    }
                }
            }
            AnswerField(text: $words, dictation: dictation, compact: true)
            StepButtons(out: "Skip") {
                done(false)
            } main: {
                Button("Keep it", action: keep)
                    .buttonStyle(InkButtonStyle(isSmall: true))
                    .disabled(words.trimmed.isEmpty)
            }
        }
    }

    private func after(_ felt: Felt) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("It's kept.").font(.lfBodyMedium)
            if let earlier = season.earlierFeeling(beside: felt.words) {
                Quoted(words: earlier.words, note: "What you said on \(earlier.date.formatted(.dateTime.month(.wide).day()))")
            }
            StepButtons(out: "Undo") {
                season.felt.removeAll { $0.id == felt.id }
                try? context.save()
                kept = nil
            } main: {
                Button("Done") { done(false) }.buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        }
    }

    private func keep() {
        dictation.release()
        season.feel(words)
        try? context.save()
        Reminders.shared.markHere()
        if Care.isNeeded(for: words) { done(true) } else { kept = season.felt.last }
    }
}

/// How a season has felt, in their words, a week at a time.
struct FeltList: View {
    let season: Season
    /// How many weeks to show before the rest.
    var limit = 3
    var canRemove = true

    @Environment(\.modelContext) private var context
    @State private var showsAll = false

    var body: some View {
        let weeks = season.feltWeeks()
        VStack(alignment: .leading, spacing: 16) {
            ForEach(showsAll ? weeks : Array(weeks.prefix(limit)), id: \.start) { week in
                VStack(alignment: .leading, spacing: 8) {
                    Text("Week of \(week.start.formatted(.dateTime.month(.wide).day()))").font(.lfCaption).foregroundStyle(.secondary)
                    ForEach(week.felt) { FeltRow(felt: $0, season: season, canRemove: canRemove) }
                }
            }
            if weeks.count > limit, !showsAll {
                Button("See every week") { withAnimation { showsAll = true } }.buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct FeltRow: View {
    let felt: Felt
    let season: Season
    var canRemove = true

    @Environment(\.modelContext) private var context

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(felt.date.formatted(.dateTime.weekday(.abbreviated)))
                .font(.lfCaption)
                .foregroundStyle(.secondary)
                .frame(width: 34, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(felt.words).font(.lfBody).lineSpacing(3).textSelection(.enabled)
                if felt.kind == .little { Text("A little of it").font(.lfCaption).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 0)
            if canRemove {
                Menu {
                    Button("Remove", systemImage: "trash", role: .destructive) {
                        season.felt.removeAll { $0.id == felt.id }
                        try? context.save()
                    }
                } label: {
                    Image(systemName: "ellipsis").foregroundStyle(.secondary).frame(width: 30, height: 24).contentShape(Rectangle())
                }
                .menuStyle(.button)
                .menuIndicator(.hidden)
                .buttonStyle(.plain)
                .fixedSize()
                .accessibilityLabel("More for “\(felt.words)”")
            }
        }
    }
}

/// One week of it, opened from Look back.
struct FeltWeekView: View {
    let week: FeltWeek

    /// Read again, since a word may have been taken out.
    private var felt: [Felt] { week.season.feltWeeks().first { $0.start == week.start }?.felt ?? [] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Week of \(week.start.formatted(.dateTime.month(.wide).day()))").eyebrow()
                Text("How it felt").font(.lfDisplay)
                VStack(alignment: .leading, spacing: 12) {
                    if felt.isEmpty { Text("Nothing here now.").font(.lfBody).foregroundStyle(.secondary) }
                    ForEach(felt) { FeltRow(felt: $0, season: week.season) }
                }
                NavigationLink(value: LifeStop.season(week.season.endedAt == nil ? nil : week.season)) { Text("See the season") }
                    .buttonStyle(OutlineButtonStyle(isSmall: true))
            }
            .column()
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(Paper())
        .navigationTitle(week.season.title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}
