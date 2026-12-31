import SwiftData
import SwiftUI

/// As a season closes, a line of their own that may be bigger than the season:
/// the mindset they carried, or words they kept coming back to. It becomes one
/// of the things they live by only when they say so.
struct LivedLineView: View {
    let season: Season
    let notes: [Note]

    @Query private var entries: [Entry]
    @State private var store = PrincipleStore.shared
    @State private var found: String?
    @State private var passed: Set<String> = []
    @State private var naming: PrincipleSheet?
    @State private var added = false

    private func isKept(_ line: String) -> Bool { store.all.contains { $0.line.lowercased() == line.lowercased() } }
    /// One at a time, the mindset first.
    private var line: String? {
        [season.mindset, found ?? ""].first { !$0.isEmpty && !passed.contains($0) && !isKept($0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let line {
                Text("Is this something you live by?").eyebrow()
                VStack(alignment: .leading, spacing: 14) {
                    Quoted(words: line, note: line == season.mindset ? "The mindset you carried" : "Something you kept coming back to")
                    WrapLayout(spacing: 10) {
                        Button("Yes, keep it with my principles") { naming = .begin(line) }.buttonStyle(OutlineButtonStyle(isSmall: true))
                        Button("Not this one") { withAnimation { _ = passed.insert(line) } }
                            .buttonStyle(.borderless)
                            .font(.lfCallout)
                            .foregroundStyle(Theme.tealLabel)
                            .padding(.vertical, 8)
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .modifier(SoftFill())
            } else if added {
                Text("It's with what you live by.").font(.lfCallout).foregroundStyle(.secondary)
            }
        }
        .task { await look() }
        .sheet(item: $naming) { PrincipleSheetView(sheet: $0) { _ in added = true } }
    }

    private func look() async {
        guard found == nil else { return }
        let known = store.all.flatMap { [$0.title, $0.line] } + [season.mindset, season.lookingOutFor]
        let own = LivedLine.candidates(from: LivedLine.said(in: season, notes: notes, entries: entries), besides: known.filter { !$0.isEmpty })
        guard let first = own.first else { return }
        // Apple Intelligence may say which reads most like a way to live, or that
        // none does. Without it, the one they came back to most is offered.
        found = own.count > 1 || Placer.unavailableReason == nil ? await Placer.livedLine(from: own, otherwise: first) : first
    }
}
