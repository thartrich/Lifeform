import NaturalLanguage
import SwiftUI
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// Finds the SF Symbol closest to a principle. It all happens on the device:
/// first by the principle's own words, then by Apple's built-in word
/// distances. Apple Intelligence isn't needed.
enum SymbolMatcher {
    /// Every symbol on offer that this system has.
    static let symbols: [String] = catalog.map(\.symbol).filter(exists)
    private static let available = Set(symbols)

    /// When nothing comes close.
    static let fallback = "sparkles"

    private static var remembered: [String: [String]] = [:]

    /// Symbols from closest to furthest. Empty when nothing comes close.
    static func ranked(title: String, line: String) -> [String] {
        let key = title + "\n" + line
        if let known = remembered[key] { return known }
        let titleWords = words(in: title)
        let lineWords = words(in: line)
        var result = byWords(titleWords, lineWords)
        if result.isEmpty { result = byDistance(titleWords.isEmpty ? lineWords : titleWords) }
        if result.isEmpty { result = byDistance(lineWords) }
        if remembered.count > 300 { remembered.removeAll() }
        remembered[key] = result
        return result
    }

    /// A word in the name counts three times as much as one in the line.
    private static func byWords(_ titleWords: Set<String>, _ lineWords: Set<String>) -> [String] {
        scored { choice in
            let inTitle: Int = choice.words.intersection(titleWords).count
            let inLine: Int = choice.words.intersection(lineWords).count
            let score: Int = inTitle * 3 + inLine
            return score > 0 ? Double(score) : nil
        }
    }

    private static func byDistance(_ found: Set<String>) -> [String] {
        guard let embedding = NLEmbedding.wordEmbedding(for: .english) else { return [] }
        let known = found.filter { $0.count > 3 && !common.contains($0) && embedding.contains($0) }
        guard !known.isEmpty else { return [] }
        return scored { choice in
            var closest = 2.0
            for word in choice.words where embedding.contains(word) {
                for other in known { closest = min(closest, embedding.distance(between: word, and: other)) }
            }
            return closest < 1.1 ? 2 - closest : nil
        }
    }

    /// Highest first. Equal scores keep the catalog's order, so a principle
    /// gets the same symbol every time.
    private static func scored(_ score: (Choice) -> Double?) -> [String] {
        var matches: [Match] = []
        for (index, choice) in catalog.enumerated() where available.contains(choice.symbol) {
            guard let value = score(choice) else { continue }
            matches.append(Match(index: index, symbol: choice.symbol, score: value))
        }
        matches.sort { a, b in
            if a.score == b.score { return a.index < b.index }
            return a.score > b.score
        }
        return matches.map(\.symbol)
    }

    /// A symbol and the words it stands for.
    private struct Choice {
        let symbol: String
        let words: Set<String>
    }

    private struct Match {
        let index: Int
        let symbol: String
        let score: Double
    }

    private static func words(in text: String) -> Set<String> {
        Set(text.lowercased().split { !$0.isLetter }.map(String.init))
    }

    private static func exists(_ symbol: String) -> Bool {
        #if os(iOS)
        UIImage(systemName: symbol) != nil
        #else
        NSImage(systemSymbolName: symbol, accessibilityDescription: nil) != nil
        #endif
    }

    /// What VoiceOver calls a symbol in the picker.
    static func name(of symbol: String) -> String {
        guard let entry = source.first(where: { $0.0 == symbol }),
              let word = entry.1.split(separator: " ").first else { return "Icon" }
        return word.capitalized
    }

    /// Words that say nothing about what a principle means.
    private static let common: Set<String> = [
        "that", "this", "with", "what", "when", "will", "have", "from", "your", "mine", "into",
        "them", "they", "then", "than", "every", "never", "without", "about", "which", "their"
    ]

    private static let catalog: [Choice] = source.map { entry in
        Choice(symbol: entry.0, words: Set(entry.1.split(separator: " ").map(String.init)))
    }

    /// Each symbol, with the words it stands for.
    private static let source: [(String, String)] = [
        ("drop", "clarity clear pure purity undiluted dilution honest water"),
        ("target", "focus focused core align aligns aligned alignment aim target goal precise attention"),
        ("figure.mind.and.body", "presence present now here enough being current state calm still stillness breathe breath meditate mindful peace"),
        ("arrow.triangle.2.circlepath", "revision revise continual change changing renew renewal begin again repeat habit iterate adapt"),
        ("sun.horizon", "surfaces surface rise rises rising dawn morning light hope horizon beginning"),
        ("person.3", "together togetherhood togetherness community team belong belonging everyone us people collective"),
        ("binoculars", "long view far vision future ahead foresight horizon distance perspective"),
        ("checkmark.seal", "honesty truth true truthful integrity trust promise word authentic"),
        ("shield", "courage brave bravery protect strength strong safe defend stand"),
        ("house", "family home house parent mother father children kids household"),
        ("heart", "kindness kind love loving care caring compassion gentle tender heart"),
        ("magnifyingglass", "curiosity curious question questions wonder explore learn discover search ask"),
        ("hammer", "craft make making build built work skill quality maker"),
        ("hourglass", "patience patient time slow slowly wait waiting pace hurry unhurried"),
        ("circle", "simplicity simple less minimal essential whole wholeness complete"),
        ("bird", "freedom free fly wings independence open"),
        ("gift", "gratitude grateful thankful thanks appreciate give giving generosity generous"),
        ("figure.run", "health healthy body move movement run exercise energy fitness active"),
        ("leaf", "growth grow growing grown plant plants seed nature tend"),
        ("lifepreserver", "service serve serving help helping support rescue"),
        ("balloon", "play playful fun joy joyful laugh laughter delight light-hearted"),
        ("sparkles", "faith spirit spiritual sacred believe belief soul magic prayer"),
        ("flame", "passion fire burn intensity drive desire devotion wholehearted"),
        ("bolt", "power action act bold boldness decide decisive energy quick"),
        ("star", "excellence best shine dream dreams aspire remarkable"),
        ("moon", "rest sleep night quiet dark dream"),
        ("sun.max", "optimism warmth warm bright day positive sunshine happiness happy"),
        ("book", "read reading knowledge wisdom wise study story stories book"),
        ("pencil", "write writing words draw design draft"),
        ("paintbrush", "creativity creative create art artist beauty beautiful color imagination"),
        ("music.note", "music rhythm song sing harmony dance"),
        ("camera", "notice noticing see photograph image memory memories"),
        ("globe", "world earth global impact planet"),
        ("mountain.2", "challenge climb mountain endure endurance resilience resilient persist persistence hard"),
        ("tree", "roots root rooted grounded forest tree deep steady"),
        ("water.waves", "wave waves sea ocean flow flowing river tide"),
        ("wind", "let go release ease easy air lightness"),
        ("map", "journey path way travel adventure direction road"),
        ("safari", "compass guide guided north purpose purposeful meaning values"),
        ("bubble.left.and.bubble.right", "conversation talk speak voice communicate dialogue say"),
        ("ear", "listen listening hear heard"),
        ("eye", "awareness aware watch seeing attention observe"),
        ("brain.head.profile", "think thinking mind thought thoughtful reason"),
        ("lightbulb", "idea ideas insight invent invention innovate innovation inspire"),
        ("key", "access unlock secret responsibility own ownership"),
        ("lock", "privacy private boundary boundaries secure"),
        ("hand.raised", "no refuse limit limits stop respect"),
        ("scalemass", "balance fair fairness justice equal equality measure"),
        ("flag", "finish commitment commit committed goal milestone win"),
        ("infinity", "always forever endless lasting eternal legacy"),
        ("puzzlepiece", "connect connection connected fit solve problem"),
        ("link", "bond relationship relationships friend friends friendship loyalty loyal"),
        ("cup.and.saucer", "slowdown pause morning ritual comfort hospitality"),
        ("fork.knife", "food eat eating cook cooking meal table"),
        ("dumbbell", "discipline disciplined effort train practice consistent consistency")
    ]
}

/// A principle's symbol in a soft teal circle.
struct PrincipleIcon: View {
    let symbol: String
    var size: CGFloat = 36

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.44, weight: .medium))
            .foregroundStyle(Theme.tealLabel)
            .frame(width: size, height: size)
            .background(Theme.tealLabel.opacity(0.12), in: Circle())
            .accessibilityHidden(true)
    }
}

/// The symbol a principle has, and every other one it could have.
struct IconPicker: View {
    /// nil while Lifeform chooses.
    @Binding var picked: String?
    let suggested: String

    @State private var isOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Icon").font(.lfBodyMedium)
            HStack(spacing: 14) {
                PrincipleIcon(symbol: picked ?? suggested, size: 44)
                Text(picked == nil ? "Chosen to match your words" : "Chosen by you")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Button(isOpen ? "Close" : "Change") {
                    withAnimation(.easeInOut(duration: 0.25)) { isOpen.toggle() }
                }
                .buttonStyle(OutlineButtonStyle(isSmall: true))
            }
            if isOpen {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 8)], spacing: 8) {
                    ForEach(SymbolMatcher.symbols, id: \.self) { symbol in
                        let isOn = symbol == (picked ?? suggested)
                        Button { picked = symbol } label: {
                            Image(systemName: symbol)
                                .font(.system(size: 18, weight: .medium))
                                .foregroundStyle(isOn ? Color.white : Theme.tealLabel)
                                .frame(width: 44, height: 44)
                                .background(isOn ? Theme.teal : Color.clear, in: Circle())
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(SymbolMatcher.name(of: symbol))
                        .accessibilityAddTraits(isOn ? .isSelected : [])
                    }
                }
                if picked != nil {
                    Button("Match my words again") { picked = nil }
                        .buttonStyle(.plain)
                        .font(.lfCallout.weight(.medium))
                        .foregroundStyle(Theme.tealLabel)
                }
            }
        }
    }
}
