import Foundation

/// One principle. The text lives in `principles.json` so it can be
/// refined without touching code.
struct Principle: Codable, Identifiable, Hashable {
    let id: String
    let number: Int
    let title: String
    let line: String
    let note: String?
    let questions: [String]
}

struct Principles: Codable {
    let name: String
    let opening: String
    let intentionPrompt: String
    let closing: String
    let all: [Principle]

    private enum CodingKeys: String, CodingKey {
        case name, opening, intentionPrompt, closing
        case all = "principles"
    }

    static let shared: Principles = {
        guard let url = Bundle.main.url(forResource: "principles", withExtension: "json"),
              let data = try? Data(contentsOf: url)
        else { fatalError("principles.json isn't in the app. Check its name and its Target Membership.") }
        do {
            return try JSONDecoder().decode(Principles.self, from: data)
        } catch {
            fatalError("principles.json couldn't be read: \(error)")
        }
    }()

    func principle(id: String) -> Principle? {
        all.first { $0.id == id }
    }

    /// The principles and questions for a given morning.
    ///
    /// With `count` principles a day, the set rotates so every principle comes
    /// up equally often over a week, and each principle's question changes each
    /// time it returns.
    func steps(for date: Date, count: Int) -> [PracticeStep] {
        let total = all.count
        guard total > 0 else { return [] }
        let perDay = max(1, min(count, total))
        let day = Self.dayNumber(for: date)
        return (0..<perDay).map { i in
            let slot = day * perDay + i
            let principle = all[slot % total]
            let round = slot / total
            let question = principle.questions.isEmpty
                ? "What comes up for you?"
                : principle.questions[round % principle.questions.count]
            return PracticeStep(principle: principle, question: question)
        }
    }

    static func dayNumber(for date: Date, calendar: Calendar = .current) -> Int {
        let reference = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1))!
        let days = calendar.dateComponents([.day],
                                           from: calendar.startOfDay(for: reference),
                                           to: calendar.startOfDay(for: date)).day ?? 0
        return max(0, days)
    }
}

struct PracticeStep: Hashable {
    let principle: Principle
    let question: String
}
