import SwiftData
import SwiftUI

/// The season and the principles, first in My designed life, since both run
/// across every part of it.
struct SeasonHome: View {
    @Query(sort: \Season.startedAt, order: .reverse) private var seasons: [Season]
    @Query private var notes: [Note]
    @AppStorage(SettingsKey.values) private var values = ""

    private var season: Season? { seasons.first { $0.isOpen } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("This season").eyebrow()
            NavigationLink(value: LifeStop.season(nil)) { card }.buttonStyle(.plain)
            NavigationLink(value: LifeStop.principles) { principles }.buttonStyle(.plain)
        }
    }

    private var card: some View {
        row(symbol: "leaf") {
            if let season {
                HStack(spacing: 10) {
                    Text(season.title).font(.lfTitle3.weight(.bold)).lineSpacing(3).foregroundStyle(season.home.map { Theme.area($0).label } ?? Theme.ink)
                    AreaDots(areas: season.areas)
                }
                detail(season.span)
                if !season.lookingOutFor.isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: "sun.horizon").font(.lfCallout).foregroundStyle(Theme.tealLabel).accessibilityLabel("Declaration")
                        Text(season.lookingOutFor).font(.lfBodyMedium).lineSpacing(3)
                    }
                    .padding(.vertical, 4)
                }
                if !season.mindset.isEmpty { detail(season.mindset) }
                if let habit = SeasonHelp.habit(of: season, in: notes)?.habit { detail(habit.words) }
                if !season.commitment.isEmpty { detail(season.commitment) }
                if let step = SeasonPage.page(of: season, in: notes)?.step, !step.isEmpty { detail("Next: \(step)") }
            } else {
                Text("What season are you in?").font(.lfTitle3.weight(.bold))
                detail("What you're working on in one part of your life for this time.")
            }
        }
    }

    private var principles: some View {
        let titles = PrincipleStore.shared.all.map(\.title)
        return row(symbol: "sparkles") {
            Text("What I live by").font(.lfBodyMedium)
            detail(titles.isEmpty ? (values.trimmed.isEmpty ? "Your values and principles" : values.trimmed) : titles.joined(separator: ". "))
                .lineLimit(2)
        }
    }

    private func detail(_ words: String) -> some View {
        Text(words).font(.lfCallout).foregroundStyle(.secondary).lineSpacing(3)
    }

    private func row<Words: View>(symbol: String, @ViewBuilder words: () -> Words) -> some View {
        HStack(alignment: .top, spacing: 14) {
            PrincipleIcon(symbol: symbol)
            VStack(alignment: .leading, spacing: 5) { words() }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right").font(.lfCaption).foregroundStyle(.secondary).padding(.top, 5).accessibilityHidden(true)
        }
        .foregroundStyle(Theme.ink)
        .padding(18)
        .modifier(SoftFill())
        .contentShape(RoundedRectangle(cornerRadius: 18))
    }
}

/// What someone values and the principles they live by.
struct LiveByView: View {
    @AppStorage(SettingsKey.values) private var values = ""
    @State private var editing = false

    var body: some View {
        ScrollView { words.column() }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .background(Paper())
            .navigationTitle("What I live by")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .sheet(isPresented: $editing) { ValuesEditor() }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("What I live by").font(.lfDisplay)
            Button { editing = true } label: {
                Text(values.isEmpty ? "Say what you value, in a sentence or two." : values)
                    .font(.lfBody)
                    .lineSpacing(4)
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(values.isEmpty ? .secondary : .primary)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Edits what you value")
            if PrincipleStore.shared.all.isEmpty {
                NavigationLink("Add principles", value: LifeStop.addPrinciples)
                    .buttonStyle(.outline)
            } else {
                PrincipleCards()
                NavigationLink("Edit principles", value: LifeStop.editPrinciples)
                    .buttonStyle(.outline)
            }
        }
    }
}
