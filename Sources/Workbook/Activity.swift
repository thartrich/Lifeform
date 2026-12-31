import Foundation

/// A guided page of the workbook, described as data. The activities themselves
/// are listed in Activities.swift, so adding one is adding to that list.
/// Lifeform asks; the words are the person's.
struct Activity: Identifiable, Hashable {
    /// Saved with every page, so it never changes once an activity is out.
    let id: String
    let title: String
    /// One line, on its card.
    let summary: String
    let goodFor: String
    let whatYouDo: String
    let whatYouLeaveWith: String
    let symbol: String
    let need: Need
    let home: Home
    /// Areas it helps with besides the one it was made for.
    var alsoFor: [String] = []
    let board: Board
    /// Above the board.
    let boardQuestion: String
    /// What a card holds, shown where the next one is typed.
    let cardPrompts: [String]
    var starter: Starter = .none
    /// A line above the board, such as the commitment the page is about.
    var lead: PageAnswer?
    /// Asked after the board, in order.
    let steps: [ActivityStep]
    /// The last question, which leaves the person with one small thing to do.
    let smallTryQuestion: String

    /// What someone might come looking for.
    enum Need: String, CaseIterable, Identifiable {
        case knowYourself = "Know yourself"
        case seeWhere = "See where you are"
        case choose = "Choose a direction"
        case makeReal = "Make it real"
        case hard = "When it's hard"
        case lookBack = "Make sense of it"
        case others = "With other people"

        var id: String { rawValue }
    }

    /// The part of life it was made for.
    enum Home: Hashable {
        case wholeLife
        case area(String)
        /// Works for any part of a life, areas people add included.
        case any
    }

    /// Cards the board can begin with, all from the person's own words.
    enum Starter { case none, areas, evenings, motive }

    var area: String? {
        if case .area(let name) = home { name } else { nil }
    }

    /// Everything search looks through.
    func matches(_ words: String) -> Bool {
        let all = [title, summary, goodFor, whatYouDo, whatYouLeaveWith, need.rawValue, area ?? "", alsoFor.joined(separator: " ")]
        return all.joined(separator: " ").localizedStandardContains(words)
    }

    /// The questions after the board, before anything is written. A choice and
    /// the words about it are kept as two answers.
    func blankAnswers(commitment: String) -> [PageAnswer] {
        var blank: [PageAnswer] = []
        if var lead {
            if lead.id == "commitment" { lead.text = commitment }
            blank.append(lead)
        }
        for step in steps {
            if let choosing = step.choosing {
                blank.append(PageAnswer(id: step.choiceID, label: step.label, question: choosing))
            }
            if let writing = step.writing {
                blank.append(PageAnswer(id: step.id, label: step.choosing == nil ? step.label : "In your words", question: writing))
            }
        }
        return blank
    }

    /// The cards a new page begins with. An area's card says what the person
    /// calls it now.
    func blankItems(areas: [String], name: (String) -> String = { $0 }) -> [PageItem] {
        guard starter == .areas else { return [] }
        if case .sizes = board {
            return areas.map { PageItem(id: "area " + $0, text: name($0), x: 1, y: 1) }
        }
        return areas.enumerated().map { index, area in
            let angle = Double(index) / Double(max(areas.count, 1)) * 2 * Double.pi - Double.pi / 2
            return PageItem(id: "area " + area, text: name(area), x: 0.5 + 0.31 * cos(angle), y: 0.5 + 0.31 * sin(angle))
        }
    }

    /// What can be chosen at a step. When a pile is empty, everything can.
    func choices(for step: ActivityStep, items: [PageItem]) -> [String] {
        let all = items.map(\.text)
        switch step.from {
        case .cards: return all
        case .places: return board.places
        case .place(let name):
            let there = items.filter { board.place(of: $0) == name }.map(\.text)
            return there.isEmpty ? all : there
        }
    }
}

/// One question after the board: choose something, write about it, or both.
struct ActivityStep: Hashable {
    enum Source: Hashable {
        case cards
        /// The board's own places, such as the ripples.
        case places
        /// Only the cards in one of them.
        case place(String)
    }

    let id: String
    let label: String
    var choosing: String?
    var from: Source = .cards
    var writing: String?

    var choiceID: String { id + " pick" }
}

/// One question on a page, with what the person wrote.
struct PageAnswer: Codable, Hashable, Identifiable {
    var id: String
    var label: String
    var question: String
    var text: String = ""

    var isChoice: Bool { id.hasSuffix(" pick") }
}

/// One card on a page's board, and where the person put it.
struct PageItem: Codable, Hashable, Identifiable {
    var id: String = UUID().uuidString
    var text: String
    /// From 0 to 1 across and down the board, so it reads the same at any size.
    var x: Double = 0.5
    var y: Double = 0.5
    /// The pile it's in, when the board has piles.
    var pile: String = ""
    /// False until the person has put it somewhere.
    var isPlaced: Bool = false
}
