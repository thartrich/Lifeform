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
