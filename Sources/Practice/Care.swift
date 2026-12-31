import SwiftUI

/// Notices words that may mean someone could hurt themselves, so the first
/// thing they see is where to get help. It's a plain list of phrases, read on
/// this device and never kept or sent. It works without Apple Intelligence,
/// and it would rather show help once too often.
enum Care {
    private static let phrases = [
        "kill myself", "killing myself", "end my life", "ending my life", "take my life", "take my own life",
        "taking my own life", "end it all", "suicide", "suicidal", "want to die", "wanna die", "wish i was dead",
        "wish i were dead", "better off dead", "better off without me", "hurt myself", "hurting myself",
        "harm myself", "harming myself", "self harm", "cutting myself", "no reason to live", "nothing to live for",
        "don't want to live", "dont want to live", "don't want to be alive", "dont want to be alive",
        "don't want to be here anymore", "dont want to be here anymore", "can't go on", "cant go on",
    ]

    static func isNeeded(for words: String) -> Bool {
        let plain = words.lowercased()
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "-", with: " ")
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        return phrases.contains { plain.contains($0) }
    }

    /// Words about having no worth, or nobody beside them. It isn't an
    /// emergency, but it asks about a person before it asks about anything else.
    static func isTender(_ words: String) -> Bool {
        let said = words.lowercased().replacingOccurrences(of: "’", with: "'").split { !($0.isLetter || $0 == "'") }.map(String.init)
        if said.contains(where: ["worthless", "unloved", "unwanted", "unsupported", "useless", "lonely", "invisible", "burden"].contains),
           !said.contains(where: ["not", "never", "less"].contains) { return true }
        let not: Set<String> = ["not", "no", "never", "don't", "dont", "isn't", "wasn't", "doesn't", "didn't", "without", "can't"]
        let nobody = said.contains("nobody") || said.contains("noone") || zip(said, said.dropFirst()).contains { $0 == "no" && $1 == "one" }
        for (index, word) in said.enumerated() {
            let before = said[max(0, index - 6)..<index]
            let isMissing = before.contains(where: not.contains)
            // Being worth something, or good enough, and not feeling it.
            if isMissing, ["worth", "worthy", "valued", "loved", "wanted", "supported"].contains(word) {
                // "It's not worth it" is about something else.
                if index + 1 < said.count, ["worth", "wanted"].contains(word), ["it", "the", "to", "a", "my"].contains(said[index + 1]) { continue }
                return true
            }
            if isMissing, word == "enough", before.contains(where: ["i'm", "im", "am", "feel", "feeling"].contains), before.last == "good" || before.last.map(not.contains) == true { return true }
            // Someone at their back or on their side.
            if isMissing || nobody, ["back", "side"].contains(word), before.last == "my", before.contains(where: ["have", "has", "had", "having", "got", "on", "by"].contains) { return true }
            if nobody, ["cares", "care", "listens", "understands", "there", "likes", "loves", "wants"].contains(word) { return true }
        }
        return ["hate myself", "all alone", "so alone", "feel alone", "feeling alone", "hate who i am", "no one to talk to"].contains(where: said.joined(separator: " ").contains)
    }

    /// 988 answers calls and texts in the United States and Canada.
    static var has988: Bool { ["US", "CA"].contains(Locale.current.region?.identifier ?? "") }
}

struct CareCard: View {
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("If you might hurt yourself, please reach someone now.").font(.lfTitle3.weight(.bold)).lineSpacing(3)
            Text(Care.has988
                 ? "Call or text 988, any time of day. It's free, and a person will answer. If you're in danger right now, call 911."
                 : "Find a Helpline lists free, private lines where you are. If you're in danger right now, call your local emergency number.")
                .font(.lfBody)
                .lineSpacing(4)
            WrapLayout(spacing: 10) {
                if Care.has988 {
                    link("Call 988", "tel:988").buttonStyle(.ink)
                    link("Text 988", "sms:988").buttonStyle(.outline)
                }
                link("Find a Helpline", "https://findahelpline.com").buttonStyle(.outline)
            }
            Button("Close", action: close)
                .buttonStyle(.plain)
                .font(.lfCallout)
                .foregroundStyle(Theme.tealLabel)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SoftFill())
    }

    @ViewBuilder
    private func link(_ title: String, _ address: String) -> some View {
        if let url = URL(string: address) { Link(title, destination: url) }
    }
}
