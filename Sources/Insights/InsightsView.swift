import SwiftData
import SwiftUI

/// Daily, weekly and monthly view of how practice is taking shape, with an
/// on-device Apple Intelligence reflection for each period, or the person's own.
struct InsightsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Entry.date) private var allEntries: [Entry]
    @Query private var notes: [Note]
    @Query private var reflections: [PeriodReflection]

    @State private var period: Period = .week
    @State private var anchor = Date()
    @State private var isReflecting = false
    @State private var errorText: String?

    private var interval: DateInterval { period.interval(containing: anchor) }
    private var entries: [Entry] { allEntries.filter { interval.holds($0.date) } }
    private var saved: PeriodReflection? {
        reflections
            .filter { $0.periodRaw == period.rawValue && $0.start == interval.start }
            .max { $0.createdAt < $1.createdAt }
    }
    /// What they wrote about it themselves.
    private var own: PeriodReflection? {
        reflections.first { $0.periodRaw == period.ownRaw && $0.start == interval.start }
    }
    private var attention: Attention {
        let kept = notes.filter { $0.keptAt != nil && !$0.isFromSeason && interval.holds($0.day) }
        return Attention(marks: entries.map { ($0.date, $0.areas) } + kept.map { ($0.day, $0.areas) },
                         interval: interval)
    }
    private var isCurrentPeriod: Bool { interval.holds(Date()) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    LogTitle()
                    Picker("Period", selection: $period) {
                        ForEach(Period.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .buttonBorderShape(.capsule)
                    .tint(Theme.teal)
                    .controlSize(.large)

                    header
                    if Summarizer.unavailableReason == nil || (Assist.shared.isOn && saved != nil) { reflectionCard }
                    if own != nil || (Summarizer.unavailableReason != nil && !entries.isEmpty) { ownReflection }
                    if !attention.isEmpty { AttentionView(attention: attention, period: period) }
                    if !entries.isEmpty {
                        if !PrincipleStore.shared.all.isEmpty { principleBalance }
                        intentions
                        energy
                    }
                }
                .frame(maxWidth: 640, alignment: .leading)
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .background(Paper())
            .navigationTitle(AppSection.log.title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { LookBackSwitch() }
            .onChange(of: period) { errorText = nil }
        }
    }

    private var header: some View {
        HStack {
            Button("Earlier", systemImage: "chevron.left") { shift(-1) }
                .labelStyle(.iconOnly)
            Spacer()
            VStack(spacing: 4) {
                Text(period.label(for: interval))
                    .font(.lfTitle3)
                Text(practicedText)
                    .font(.lfCaption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Later", systemImage: "chevron.right") { shift(1) }
                .labelStyle(.iconOnly)
                .disabled(isCurrentPeriod)
        }
        .buttonStyle(.borderless)
    }

    private var practicedText: String {
        entries.isEmpty ? "Nothing written" : "\(entries.count) entr\(entries.count == 1 ? "y" : "ies")"
    }

    private var ownReflection: some View {
        OwnReflection(period: period, start: interval.start, isCurrent: isCurrentPeriod, page: own)
            .id(period.ownRaw + "\(interval.start.timeIntervalSince1970)")
    }

    @ViewBuilder
    private var reflectionCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Reflection", systemImage: "sparkles")
                .eyebrow()

            if let saved {
                Text(saved.summary)
                    .font(.lfBody)
                    .lineSpacing(4)
                    .textSelection(.enabled)
                if !saved.themes.isEmpty {
                    FlowTags(tags: saved.themes)
                }
                if !saved.invitation.isEmpty {
                    Text(saved.invitation)
                        .font(.lfCallout)
                        .foregroundStyle(.secondary)
                        .lineSpacing(3)
                }
                if saved.entryCount != entries.count {
                    reflectButton(title: "Refresh with new entries")
                }
            } else if entries.isEmpty {
                Text("Nothing in this \(period.title.lowercased()) yet.")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
            } else if let reason = Summarizer.unavailableReason {
                Text(reason)
                    .font(.lfCaption)
                    .foregroundStyle(.secondary)
            } else {
                reflectButton(title: "Reflect on this \(period.title.lowercased())")
            }

            if let errorText {
                Text(errorText)
                    .font(.lfCaption)
                    .foregroundStyle(.secondary)
            }
        }
        .card()
    }

    private func reflectButton(title: String) -> some View {
        Button {
            Task { await reflect() }
        } label: {
            if isReflecting {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Reflecting…")
                }
            } else {
                Text(title)
            }
        }
        .buttonStyle(.outline)
        .disabled(isReflecting || Summarizer.unavailableReason != nil)
    }

    /// How often each principle came up, so balance over time is visible.
    private var principleBalance: some View {
        let counts = Dictionary(grouping: entries.flatMap(\.answers), by: \.principleID).mapValues(\.count)
        let maxCount = max(1, counts.values.max() ?? 1)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Principles practiced")
                .eyebrow()
            ForEach(PrincipleStore.shared.all) { principle in
                let count = counts[principle.id] ?? 0
                HStack(spacing: 10) {
                    Text(principle.title)
                        .font(.lfCallout)
                        .frame(width: 190, alignment: .leading)
                        .lineLimit(1)
                    GeometryReader { geo in
                        Capsule()
                            .fill(Theme.graph.opacity(count == 0 ? 0.2 : 1))
                            .frame(width: max(6, geo.size.width * CGFloat(count) / CGFloat(maxCount)))
                    }
                    .frame(height: 8)
                    Text("\(count)")
                        .font(.lfCaption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 24, alignment: .trailing)
                }
            }
        }
    }

    private var intentions: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Intentions")
                .eyebrow()
            ForEach(entries.reversed().filter { !$0.intention.isEmpty }) { entry in
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.date.formatted(.dateTime.weekday(.abbreviated).day()))
                        .font(.lfCaption)
                        .foregroundStyle(.secondary)
                    Text("“\(entry.intention)”")
                        .font(.lfBody)
                        .lineSpacing(3)
                }
            }
        }
    }

    /// What people said when they looked back, in their own words.
    @ViewBuilder
    private var energy: some View {
        let closed = entries.reversed().filter(\.isClosed)
        quotes("What gave energy", closed.map(\.gave))
        quotes("What drained it", closed.map(\.drained))
    }

    @ViewBuilder
    private func quotes(_ title: String, _ lines: [String]) -> some View {
        let said = lines.filter { !$0.isEmpty }
        if !said.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(title).eyebrow()
                ForEach(said.indices, id: \.self) { i in
                    Text("“\(said[i])”").font(.lfBody).lineSpacing(3)
                }
            }
        }
    }

    private func shift(_ value: Int) {
        errorText = nil
        anchor = period.shift(anchor, by: value)
    }

    private func reflect() async {
        isReflecting = true
        errorText = nil
        defer { isReflecting = false }
        let current = entries
        do {
            let draft = try await Summarizer.reflect(on: current,
                                                     period: period,
                                                     label: period.label(for: interval))
            if let saved { context.delete(saved) }
            context.insert(PeriodReflection(period: period,
                                            start: interval.start,
                                            entryCount: current.count,
                                            summary: draft.summary,
                                            themes: draft.themes,
                                            invitation: draft.invitation))
            try? context.save()
        } catch {
            errorText = "Couldn't reflect just now. \(error.localizedDescription)"
        }
    }
}

/// Simple wrapping row of theme tags.
struct FlowTags: View {
    let tags: [String]
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { ForEach(tags, id: \.self) { CapsuleTag(text: $0) } }
            VStack(alignment: .leading, spacing: 6) { ForEach(tags, id: \.self) { CapsuleTag(text: $0) } }
        }
    }
}
