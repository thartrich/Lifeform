import SwiftData
import SwiftUI

/// Home: begin the practice, or see the intention being lived and close it.
struct TodayView: View {
    @Query(sort: \Entry.date, order: .reverse) private var entries: [Entry]
    @Query(sort: \Season.startedAt, order: .reverse) private var seasons: [Season]
    @AppStorage(SettingsKey.principlesPerDay) private var principlesPerDay = 3
    @AppStorage(SettingsKey.rhythm) private var rhythm: Rhythm = .daily

    @State private var principleSheet: PrincipleSheet?

    private var season: Season? { seasons.first { $0.endedAt == nil } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    hero
                    if let season { seasonCard(season) }
                    if PrincipleStore.shared.all.isEmpty { principlesInvitation } else { principlesList }
                }
                .column()
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .background(Paper())
            .navigationTitle("Today")
            .sheet(item: $principleSheet) { PrincipleSheetView(sheet: $0) }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(Date().formatted(.dateTime.weekday(.wide).month(.wide).day()))
                .eyebrow()

            if let entry = rhythm.current(in: entries) {
                Text(entry.isClosed ? rhythm.closedTitle : "Set in motion.")
                    .font(.lfDisplay)
                if !entry.intention.isEmpty {
                    Text("“\(entry.intention)”")
                        .font(.lfTitle3)
                        .lineSpacing(3)
                }
                HStack(spacing: 10) {
                    if !entry.isClosed {
                        Button(rhythm.closeTitle) { AppState.shared.sheet = .close }
                            .buttonStyle(.ink)
                    }
                    Button("Practice again") { AppState.shared.sheet = .practice }
                        .buttonStyle(.outline)
                }
            } else {
                Text("Arrive whole.")
                    .font(.lfDisplay)
                Text("A few quiet minutes\(stepTitles) to set \(rhythm.span) in motion.")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
                Button {
                    AppState.shared.sheet = .practice
                } label: {
                    HStack(spacing: 10) {
                        LifeformMark()
                            .fill(.white)
                            .frame(width: 32, height: 32)
                            .accessibilityHidden(true)
                        Text("Begin")
                    }
                }
                .buttonStyle(.ink)
            }
        }
    }

    /// " with Togetherhood and The Long View", or nothing before any are written.
    private var stepTitles: String {
        let titles = PrincipleStore.shared.steps(for: Date(), count: principlesPerDay).map(\.principle.title)
        return titles.isEmpty ? "" : " with " + ListFormatter.localizedString(byJoining: titles)
    }

    private func seasonCard(_ season: Season) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("This season").eyebrow()
            if !season.name.isEmpty {
                Text(season.name).font(.lfTitle3)
            }
            if !season.commitment.isEmpty {
                Text(season.commitment)
                    .font(.lfBody)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SoftFill())
    }

    /// In place of the list until there's a principle to show.
    private var principlesInvitation: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Principles").eyebrow()
            Text("What do you live by?").font(.lfTitle3)
            Text("Pick a few words to start, or find your own.")
                .font(.lfBody)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
            Button("Add principles") { principleSheet = .add }
                .buttonStyle(.outline)
                .padding(.top, 4)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SoftFill())
    }

    /// A card each, two across where there's room. Each opens into more.
    private var principlesList: some View {
        let icons = PrincipleStore.shared.icons
        return VStack(alignment: .leading, spacing: 16) {
            Text("Principles")
                .eyebrow()
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12, alignment: .top)],
                      alignment: .leading, spacing: 12) {
                ForEach(PrincipleStore.shared.all) { principle in
                    Button { principleSheet = .detail(principle) } label: {
                        card(for: principle, icon: icons[principle.id] ?? SymbolMatcher.fallback)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func card(for principle: Principle, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            PrincipleIcon(symbol: icon)
                .padding(.bottom, 6)
            Text("\(principle.number). \(principle.title)")
                .font(.lfTitle3.weight(.bold))
            if !principle.line.isEmpty {
                Text(principle.line)
                    .font(.lfBody)
                    .lineSpacing(3)
            }
        }
        .multilineTextAlignment(.leading)
        .foregroundStyle(Theme.ink)
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .modifier(SoftFill())
        .contentShape(RoundedRectangle(cornerRadius: 18))
    }
}
