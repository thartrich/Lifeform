import SwiftUI

/// A card for each principle, two across where there's room. Each opens into
/// more, and the last one adds another.
struct PrincipleCards: View {
    @State private var sheet: PrincipleSheet?

    var body: some View {
        let icons = PrincipleStore.shared.icons
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12, alignment: .top)],
                  alignment: .leading, spacing: 12) {
            ForEach(PrincipleStore.shared.all) { principle in
                Button { sheet = .detail(principle) } label: {
                    card(for: principle, icon: icons[principle.id] ?? SymbolMatcher.fallback)
                }
                .buttonStyle(.plain)
            }
            Button { sheet = .add } label: { addTile }
                .buttonStyle(.plain)
        }
        .sheet(item: $sheet) { PrincipleSheetView(sheet: $0) }
    }

    /// The last tile, outlined so the principles stay in front.
    private var addTile: some View {
        VStack(alignment: .leading, spacing: 12) {
            PrincipleIcon(symbol: "plus")
            Text("Add a principle")
                .font(.lfBodyMedium)
                .foregroundStyle(Theme.tealLabel)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.line, lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 18))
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
