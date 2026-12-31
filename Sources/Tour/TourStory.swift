import Foundation

/// The pieces of the guided tour. It's a story to look through: everything in
/// it is written here, so it never reads or changes anyone's own pages.
struct TourMoment: Identifiable {
    let id: String
    let date: String
    let title: String
    let story: String
    let steps: [TourStep]
}

struct TourStep {
    let caption: String
    var detail = ""
    var device: TourDevice = .phone
    /// The part of the app on screen, such as "Today".
    let place: String
    let screen: [TourBlock]
}

enum TourDevice {
    case phone, pad, mac

    var name: String {
        switch self {
        case .phone: "Her iPhone"
        case .pad: "Her iPad"
        case .mac: "Her Mac"
        }
    }

    var symbol: String {
        switch self {
        case .phone: "iphone"
        case .pad: "ipad"
        case .mac: "macbook"
        }
    }
}

/// The parts of Ines's life. The last is one she added. They're apart from
/// the person's own areas, which may have other names.
enum TourArea: String, CaseIterable, Identifiable {
    case work = "Work", personal = "Personal", social = "Social", impact = "Impact", recreation = "Recreation", making = "Making"

    var id: Self { self }

    var symbol: String {
        switch self {
        case .work: "briefcase"
        case .personal: "person"
        case .social: "person.2"
        case .impact: "globe"
        case .recreation: "figure.hiking"
        case .making: "hammer"
        }
    }

    var color: AreaColor { self == .making ? Theme.firstAdded : Theme.area(rawValue) }
}

/// A line with a date and what was said, in her own words.
struct TourLine: Hashable {
    let note: String
    let words: String
    var areas: [TourArea] = []
    var isMilestone = false
}

struct TourOption: Hashable {
    let title: String
    var detail = ""
}

/// What a screen is made of, from the top down.
enum TourBlock {
    case greeting(String)
    case label(String)
    case title(String)
    case words(String)
    case text(String)
    case quiet(String)
    /// A question, after a few of her words when it follows from them.
    case question(String, quoting: String? = nil)
    case answer(String)
    /// The field on Today.
    case field(String)
    case quoted(String, note: String)
    case facts([TourLine])
    case card([TourBlock])
    case chips([String], on: Set<String>)
    case areas(on: Set<TourArea>)
    case choices([TourOption], on: Int?)
    case piles([TourLine])
    case lines([TourLine])
    case notification(String, String)
    case breath
    case wheel([TourArea: Double])
    case lifeLines([TourArea: String])
    /// The days of a month that touched each part of her life.
    case days([TourArea: [Int]], count: Int)
    case circles(after: String, then: String, Habit.Ease?, movable: Bool = true)
    case habit(String)
    case ahead(String)
    case milestone(String, TourArea, String)
    case people([String], String)
    case sides([TourLine])
    /// The first is teal and goes on with the story. The rest are only drawn.
    case buttons(String?, [String] = [])
}
