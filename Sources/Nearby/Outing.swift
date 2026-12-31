import Foundation

/// A step that's about going somewhere, and the plan it can become. The words
/// that count, the choices and the searches are all here to reword.
///
/// It's read on this device from plain lists, so it works without Apple
/// Intelligence.
struct Outing: Equatable {
    enum Kind: CaseIterable {
        case eating, coffee, walking, looking, books, water, anywhere
    }

    /// When it's most likely to be, which only fills in a time to change.
    enum Hour {
        case evening, midday, morning

        var hour: Int {
            switch self {
            case .evening: 19
            case .midday: 12
            case .morning: 10
            }
        }
    }

    var kind: Kind
    var hour: Hour
    /// A kind of food they named, such as "noodle".
    var food: String?

    var question: String { hour == .evening ? "What sort of evening?" : "What sort of outing?" }

    // MARK: Reading the step

    /// Places, and what counts as saying one.
    private static let places: [(kind: Kind, words: [String])] = [
        (.coffee, ["cafe", "café", "coffee shop", "tea house", "coffee with", "for coffee", "for a coffee", "tea with", "bakery"]),
        (.eating, ["restaurant", "bistro", "diner", "pub", "brewery", "wine bar", "dinner out", "lunch out", "breakfast out", "brunch",
                   "eat out", "eating out", "eat somewhere", "date night", "dinner with", "lunch with", "breakfast with", "drinks with",
                   "out for dinner", "out for lunch", "out for breakfast", "out for drinks", "out to dinner", "out to lunch", "out to eat"]),
        (.books, ["bookstore", "bookshop", "library"]),
        (.water, ["beach", "lake", "waterfront", "go swimming", "a swim"]),
        (.looking, ["museum", "gallery", "exhibit", "exhibition", "aquarium", "zoo", "planetarium"]),
        (.walking, ["hike", "hiking", "trail", "picnic", "botanical garden", "arboretum", "nature preserve", "go for a walk", "take a walk",
                    "go on a walk", "walk with", "walk somewhere", "a long walk", "to the park", "in the park", "a park"]),
        (.anywhere, ["go somewhere", "somewhere new", "somewhere quiet", "somewhere else", "somewhere different", "evening out", "night out", "day out", "afternoon out",
                     "morning out", "an outing", "get out of the house", "out of the house", "day trip"]),
    ]

    /// Foods worth passing on to a search, when they name one.
    private static let foods: Set<String> = [
        "noodle", "ramen", "sushi", "pizza", "taco", "thai", "indian", "italian", "mexican", "korean", "chinese", "japanese", "vietnamese",
        "greek", "french", "spanish", "ethiopian", "lebanese", "turkish", "seafood", "vegan", "vegetarian", "barbecue", "burger", "dumpling",
        "tapas", "curry", "pho", "steak", "soup", "brunch", "breakfast",
    ]

    /// These say it's at home, isn't an outing, or happens every day.
    private static let athome = ["at home", "at the table", "in the kitchen", "stay in", "order in", "takeout", "take out", "delivery", "every day",
                                 "each day", "every morning", "every evening", "every night", "daily", "instead of", "video"]
    private static let refusals: Set<String> = ["no", "not", "don't", "stop", "skip", "less", "fewer", "without", "never", "avoid"]
    /// A step that opens like this is about something to do first.
    private static let errands: Set<String> = ["call", "text", "email", "message", "cook", "make", "bake", "clean", "list", "ask", "wash", "remember", "cancel"]

    /// nil unless the step is plainly about going somewhere.
    init?(_ step: String) {
        let words = Self.tokens(step)
        guard let first = words.first, words.count <= 40, !Self.errands.contains(first) else { return nil }
        let line = " " + words.joined(separator: " ") + " "
        func says(_ phrase: String) -> Bool { line.contains(" \(phrase) ") || line.contains(" \(phrase)s ") }
        guard !Self.athome.contains(where: says) else { return nil }
        let food = words.lazy.compactMap(Self.food).first
        guard let kind = Self.places.first(where: { $0.words.contains(where: says) })?.kind else { return nil }
        // "No dinner out" isn't an outing, but "Dinner out, no phones" is.
        guard !words.prefix(3).contains(where: Self.refusals.contains) || words.prefix(2).joined(separator: " ").hasSuffix(" out") else { return nil }
        self.kind = kind
        self.food = kind == .eating || kind == .anywhere ? food : nil

        if says("breakfast") || says("morning") {
            hour = .morning
        } else if says("lunch") || says("brunch") || says("noon") || says("afternoon") {
            hour = .midday
        } else if says("evening") || says("dinner") || says("night") || says("tonight") || says("drinks") || kind == .eating {
            hour = .evening
        } else {
            hour = .morning
        }
    }

    private static func food(_ word: String) -> String? {
        if foods.contains(word) { return word }
        guard word.hasSuffix("s") else { return nil }
        let one = String(word.dropLast())
        return foods.contains(one) ? one : nil
    }

    static func tokens(_ text: String) -> [String] {
        text.lowercased().replacingOccurrences(of: "’", with: "'")
            .split { !($0.isLetter || $0.isNumber || $0 == "'") }.map(String.init)
    }

    // MARK: What sort

    enum Sort: String, CaseIterable, Identifiable {
        case different, quiet, near
        var id: Self { self }

        var title: String {
            switch self {
            case .different: "A bit different"
            case .quiet: "Somewhere quiet"
            case .near: "Not far"
            }
        }

        /// How far around the town to look, in meters.
        var reach: Double { self == .near ? 5_000 : 16_000 }
        static let furtherOut: Double = 40_000
    }

    /// "10 miles", or kilometers where those are used.
    static func far(_ meters: Double, locale: Locale = .current) -> String {
        let isMetric = locale.measurementSystem == .metric
        let count = max(1, Int((meters / (isMetric ? 1_000 : 1_609.344)).rounded()))
        return "\(count) \(isMetric ? "kilometer" : "mile")\(count == 1 ? "" : "s")"
    }

    /// What's searched for when Apple Intelligence can't help.
    func searches(_ sort: Sort) -> [String] {
        let usual = Self.usual(kind, sort)
        guard let food else { return usual }
        return ["\(food) restaurant"] + usual.prefix(1)
    }

    private static func usual(_ kind: Kind, _ sort: Sort) -> [String] {
        switch (kind, sort) {
        case (.eating, .different): ["tapas restaurant", "noodle restaurant", "small plates restaurant"]
        case (.eating, .quiet): ["quiet restaurant", "small restaurant", "wine bar"]
        case (.eating, .near): ["restaurant", "bistro"]
        case (.coffee, .different): ["coffee roaster", "tea house", "bakery"]
        case (.coffee, .quiet): ["quiet cafe", "tea house"]
        case (.coffee, .near): ["cafe", "bakery"]
        case (.walking, .different): ["scenic view", "historic garden", "hiking trail"]
        case (.walking, .quiet): ["nature preserve", "botanical garden", "quiet park"]
        case (.walking, .near): ["park", "walking trail"]
        case (.looking, .different): ["small museum", "art gallery", "historic house"]
        case (.looking, .quiet): ["art gallery", "small museum", "botanical garden"]
        case (.looking, .near): ["museum", "art gallery"]
        case (.books, .different): ["used bookstore", "independent bookstore"]
        case (.books, .quiet): ["library", "bookstore"]
        case (.books, .near): ["bookstore", "library"]
        case (.water, .different): ["waterfront park", "beach", "marina"]
        case (.water, .quiet): ["lake", "beach", "nature preserve"]
        case (.water, .near): ["beach", "lake", "swimming"]
        case (.anywhere, .different): ["small museum", "scenic view", "tapas restaurant"]
        case (.anywhere, .quiet): ["botanical garden", "quiet cafe", "small museum"]
        case (.anywhere, .near): ["park", "cafe", "bookstore"]
        }
    }

    // MARK: What Apple Intelligence is asked

    static let instructions = "You help find places on a map. You only answer in the form you're given, never with advice, comments or names of places."

    func searchPrompt(_ step: String, sort: Sort) -> String {
        """
        Someone wants to do this: \(step.prefix(300))
        They'd like: \(sort.title.lowercased())

        Write three short searches for a map, two or three words each, one on each line. \
        Name kinds of places, such as "quiet restaurant", "art gallery" or "waterfront park". \
        Never name a person, a town or one particular place.
        """
    }

    /// Only kinds of places are let through. A word from their step goes only
    /// if it's a plain word for a place or a food, so nothing private is sent.
    static func readSearches(_ reply: String, step: String) -> [String] {
        let theirs = Set(tokens(step))
        var found: [String] = []
        for line in reply.split(whereSeparator: { $0.isNewline || $0 == "," }) {
            let words = tokens(String(line)).filter { Int($0) == nil }
            let phrase = words.joined(separator: " ")
            guard (1...4).contains(words.count), phrase.count <= 40, !found.contains(phrase), words.contains(where: known.contains) else { continue }
            guard words.allSatisfy({ known.contains($0) || (describing.contains($0) && !theirs.contains($0)) }) else { continue }
            found.append(phrase)
            if found.count == 3 { break }
        }
        return found
    }

    /// Every word from the lists above, which say what kind of place it is.
    private static let known: Set<String> = {
        var all = foods
        for kind in Kind.allCases { for sort in Sort.allCases { all.formUnion(usual(kind, sort).flatMap(tokens)) } }
        return all.union([
            "pub", "brewery", "diner", "gallery", "zoo", "aquarium", "planetarium", "arboretum", "garden", "gardens", "museum", "park", "trail",
            "market", "farmers", "pier", "harbor", "river", "riverside", "overlook", "castle", "bowling", "arcade", "skating", "rink", "climbing",
            "mini", "golf", "picnic", "area", "pottery", "studio", "greenhouse", "winery", "vineyard", "orchard", "farm", "dessert", "ice", "cream",
            "chocolate", "record", "shop", "store", "antique", "bar", "rooftop", "lighthouse", "forest", "nature", "hike", "bookshop", "place", "spot",
        ])
    }()
    private static let describing: Set<String> = ["quiet", "small", "cozy", "local", "calm", "casual", "outdoor", "indoor", "scenic", "historic",
                                                  "neighborhood", "family", "live", "modern", "traditional", "with", "a", "view", "and"]

    func pickPrompt(_ step: String, sort: Sort, places: [String]) -> String {
        """
        Someone wants to do this: \(step.prefix(300))
        They'd like: \(sort.title.lowercased())

        Places:
        \(places.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n"))

        Which three fit best? Answer with their numbers only, separated by commas.
        """
    }

    /// Places in the list, best first. Anything else in the answer is dropped.
    static func readPicks(_ reply: String, of count: Int) -> [Int] {
        var picks: [Int] = []
        for digits in reply.split(whereSeparator: { !$0.isNumber }) {
            guard let number = Int(digits), (1...max(1, count)).contains(number), count > 0, !picks.contains(number - 1) else { continue }
            picks.append(number - 1)
            if picks.count == 3 { break }
        }
        return picks
    }
}

/// The days on offer: the next Friday and Saturday, or one they choose.
enum OutingDay {
    static func choices(after now: Date = Date(), calendar: Calendar = .current) -> [Date] {
        let today = calendar.startOfDay(for: now)
        return [6, 7].compactMap { calendar.nextDate(after: today, matching: DateComponents(weekday: $0), matchingPolicy: .nextTime) }
            .map(calendar.startOfDay).sorted()
    }

    static func at(_ hour: Outing.Hour, on day: Date, calendar: Calendar = .current) -> Date {
        calendar.date(bySettingHour: hour.hour, minute: 0, second: 0, of: day) ?? day
    }
}

/// Where someone lives, or somewhere close to it. The point is the middle of
/// town, kept so it doesn't have to be looked up again.
struct Town: Codable, Hashable {
    var name: String
    var latitude: Double
    var longitude: Double

    /// "Eastfield", for a sentence.
    var short: String { name.split(separator: ",").first.map(String.init) ?? name }
}

/// The one place they chose. The others are forgotten.
struct OutingPlan: Codable, Hashable {
    var place: String
    var address: String
    var latitude: Double
    var longitude: Double
    var when: Date
    /// What they want to remember that day. It starts as their step.
    var note: String
    var madeAt = Date()
    var inCalendar = false

    /// Shows on the page until the day is over.
    func isAhead(_ now: Date = Date(), calendar: Calendar = .current) -> Bool {
        when >= now || calendar.isDate(when, inSameDayAs: now)
    }

    /// The morning after, when Today asks how it went.
    func morningAfter(calendar: Calendar = .current) -> Date? {
        calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: when))
    }

    var end: Date { when.addingTimeInterval(2 * 60 * 60) }

    /// "Friday, January 8, 7 PM"
    var whenText: String { "\(when.formatted(.dateTime.weekday(.wide).month(.wide).day())), \(when.formatted(date: .omitted, time: .shortened))" }

    var mapsURL: URL? {
        var parts = URLComponents(string: "https://maps.apple.com/")
        parts?.queryItems = [URLQueryItem(name: "q", value: place), URLQueryItem(name: "ll", value: "\(latitude),\(longitude)")]
        return parts?.url
    }
}

extension Note {
    /// The step, when Lifeform could look for places for it. Never on a page
    /// that opened with a feeling, and not once they've said how it went.
    var outing: Outing? {
        guard isUnderway, !step.isEmpty, step != nearbyPassed, plan?.isAhead() != true, lastAnswer?.ask.isStep == true,
              !opensWithFeeling, !Feeling.isMain(in: text), !Care.isNeeded(for: "\(text). \(step)") else { return nil }
        return Outing(step)
    }

    /// Keeps the plan here, and Today asks how it went the morning after.
    func keep(_ plan: OutingPlan) {
        self.plan = plan
        askAt = plan.morningAfter()
        passes = 0
    }
}
