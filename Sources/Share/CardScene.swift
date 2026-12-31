import CoreText
import SwiftUI
#if os(iOS)
import UIKit
typealias CardPlatformFont = UIFont
#else
import AppKit
typealias CardPlatformFont = NSFont
#endif

/// The picture on a share card. Each of the five parts of life has its own,
/// drawn in its own style. A part someone added begins with the shore, and
/// anyone can pick another.
enum CardScene: String, CaseIterable, Identifiable, Codable {
    case shore, sunset, harbor, reading, friends, garden, camp

    var id: String { rawValue }

    var title: String {
        switch self {
        case .shore: "On the shore"
        case .sunset: "At sunset"
        case .harbor: "The harbor"
        case .reading: "At home"
        case .friends: "By the water"
        case .garden: "In bloom"
        case .camp: "At camp"
        }
    }

    /// The part of life's own picture, or nil for one the person added.
    static func own(_ area: String?) -> CardScene? {
        switch area {
        case "Work": .harbor
        case "Personal": .reading
        case "Social": .friends
        case "Impact": .garden
        case "Recreation": .camp
        default: nil
        }
    }

    /// The lettering and sky it was drawn with.
    var lettering: CardLettering {
        switch self {
        case .shore, .sunset: .bold
        case .harbor: .plain
        case .reading: .soft
        case .friends: .script
        case .garden: .tall
        case .camp: .slab
        }
    }
    var sky: CardSky {
        switch self {
        case .shore, .harbor: .birds
        case .sunset: .stars
        case .reading: .clouds
        case .friends, .garden, .camp: .clear
        }
    }

    /// How far down the words can go before they meet the drawing.
    var room: CGFloat {
        switch self {
        case .shore: 325
        case .garden: 330
        case .camp: 370
        case .friends: 380
        case .harbor, .reading: 390
        case .sunset: 430
        }
    }

    /// Open places in the sky, clear of the words and the drawing: x, y and size.
    var openSky: [(x: CGFloat, y: CGFloat, size: CGFloat)] {
        switch self {
        case .shore: [(205, 560, 1), (300, 500, 0.7), (890, 520, 0.8)]
        case .sunset: [(120, 590, 0.9), (250, 530, 0.6), (930, 560, 0.9), (830, 540, 0.5), (990, 660, 0.6)]
        case .harbor: [(985, 505, 0.7), (690, 715, 0.6), (570, 690, 0.8)]
        case .reading: [(500, 560, 0.6), (610, 620, 0.5), (810, 560, 0.7)]
        case .friends: [(120, 490, 0.8), (320, 555, 0.6), (560, 510, 0.7)]
        case .garden: [(110, 530, 0.9), (985, 500, 0.8), (1010, 640, 0.6)]
        case .camp: [(120, 560, 0.9), (280, 520, 0.7), (520, 540, 0.6)]
        }
    }

    var colors: [SceneColors] { SceneColors.all[self] ?? [] }
}

/// One coloring of a picture. The drawing for it is in Assets.xcassets/Cards,
/// and these are the title's color and two of the drawing's own.
struct SceneColors {
    let name: String
    let ink: Color, first: Color, second: Color

    fileprivate init(_ name: String, _ ink: Int, _ first: Int, _ second: Int) {
        self.name = name
        self.ink = Self.hex(ink)
        self.first = Self.hex(first)
        self.second = Self.hex(second)
    }

    /// The words and the mark along the bottom, and what's light in the sky.
    static let pale = hex(0xFFF3DC)

    private static func hex(_ value: Int) -> Color {
        Color(red: Double(value >> 16 & 255) / 255, green: Double(value >> 8 & 255) / 255, blue: Double(value & 255) / 255)
    }

    fileprivate static let all: [CardScene: [SceneColors]] = [
        .shore: [
            SceneColors("Peach", 0x3B1450, 0xF0A58C, 0x8C4590),
            SceneColors("Meadow", 0x4C1600, 0xAAC58F, 0x965118),
            SceneColors("Sky", 0x1B3200, 0x7EC7DD, 0x35763B),
            SceneColors("Periwinkle", 0x013229, 0xA1BAEE, 0x0B7571),
            SceneColors("Lilac", 0x00303C, 0xC9ADE1, 0x006E9B),
            SceneColors("Pink", 0x162655, 0xE3A6BD, 0x5A5CA5),
        ],
        .sunset: [
            SceneColors("Plum", 0xF9E3B4, 0x3A1C58, 0xF6B25A),
            SceneColors("Wine", 0xD9EDC8, 0x4C1835, 0xBDCA78),
            SceneColors("Ember", 0xC1F2E4, 0x511A0E, 0x7ED7AB),
            SceneColors("Forest", 0xF0DDFE, 0x003829, 0xC7B3FF),
            SceneColors("Lagoon", 0xFEDAE6, 0x00353F, 0xF1A6D6),
            SceneColors("Navy", 0xFFDDD1, 0x102D58, 0xFDA79E),
        ],
        .harbor: [
            SceneColors("Gold", 0x123B47, 0xF2B441, 0x2F7F86),
            SceneColors("Lime", 0x2B354A, 0xB0CD75, 0x547595),
            SceneColors("Mint", 0x3C2F45, 0x66D9B3, 0x736B94),
            SceneColors("Sky", 0x472E25, 0x9BC2FE, 0x936360),
            SceneColors("Pink", 0x2E3A23, 0xFAA0CC, 0x72764A),
            SceneColors("Apricot", 0x1C3C34, 0xFDA792, 0x517D64),
        ],
        .friends: [
            SceneColors("Rose", 0x7A1E3A, 0xF7B8B0, 0xE8705F),
            SceneColors("Sand", 0x6E3301, 0xE3C49F, 0xC68D32),
            SceneColors("Moss", 0x524602, 0xC7D0A3, 0x90A444),
            SceneColors("Sea", 0x02524C, 0x9BD6DE, 0x0AACC1),
            SceneColors("Sky", 0x014D69, 0xAECDF1, 0x619CE5),
            SceneColors("Lilac", 0x393E7D, 0xCEC2EE, 0xA587DB),
        ],
        .camp: [
            SceneColors("Gold", 0x16352B, 0xE9A93A, 0x4F8A4C),
            SceneColors("Lime", 0x183339, 0xAAC26B, 0x238B83),
            SceneColors("Mint", 0x242F40, 0x61CEA7, 0x3982A6),
            SceneColors("Sky", 0x3C2731, 0x87B9FE, 0x936799),
            SceneColors("Pink", 0x372C1A, 0xED97C5, 0xA46A44),
            SceneColors("Coral", 0x2A311E, 0xF89A87, 0x887A35),
        ],
        .reading: [
            SceneColors("Orange", 0x3A2412, 0xD98F3E, 0xC2572E),
            SceneColors("Leaf", 0x1D2F20, 0x67B684, 0x638A36),
            SceneColors("Blue", 0x182C3A, 0x65A8E0, 0x0889A7),
            SceneColors("Violet", 0x27273B, 0xA196E0, 0x5979C4),
            SceneColors("Orchid", 0x342333, 0xCB88BC, 0x9265B1),
            SceneColors("Coral", 0x3A2224, 0xDD8686, 0xB35A7F),
        ],
        .garden: [
            SceneColors("Sunflower", 0x1E2557, 0xF7C948, 0x4B5AA8),
            SceneColors("Mint", 0x481927, 0x64E9D0, 0x90465C),
            SceneColors("Blue", 0x362A00, 0xBCCEFF, 0x756008),
            SceneColors("Violet", 0x16330B, 0xE8BBFF, 0x436F32),
            SceneColors("Pink", 0x02332E, 0xFDB9CE, 0x077166),
            SceneColors("Peach", 0x003042, 0xFEBEA3, 0x076B8C),
        ],
    ]
}

/// The title's typeface. Each one works on every picture.
enum CardLettering: String, CaseIterable, Identifiable, Codable {
    case bold, plain, soft, script, tall, slab

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    /// Its PostScript name, which is also its file in Share/Fonts.
    var typeface: String {
        switch self {
        case .bold: "BowlbyOne-Regular"
        case .plain: "ArchivoBlack-Regular"
        case .soft: "Caprasimo-Regular"
        case .script: "Shrikhand-Regular"
        case .tall: "Anton-Regular"
        case .slab: "AlfaSlabOne-Regular"
        }
    }
    var isUppercase: Bool { self != .script && self != .soft }
    var largest: CGFloat { self == .tall ? 230 : 196 }
    var lineHeight: CGFloat {
        switch self {
        case .script, .soft: 1.04
        case .tall: 1.12
        default: 0.98
        }
    }
}

enum CardSky: String, CaseIterable, Identifiable, Codable {
    case clear, birds, clouds, stars

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

/// How a card looks. The choices don't depend on each other, so each picture
/// has 576 looks: 6 colorings, 6 letterings, 4 skies, 2 places for the words
/// and 2 directions.
struct CardLook: Equatable, Codable {
    var scene: CardScene
    var coloring = 0
    var lettering: CardLettering
    var sky: CardSky
    var isCentered = true
    var isFlipped = false

    init(_ scene: CardScene) {
        self.scene = scene
        lettering = scene.lettering
        sky = scene.sky
    }

    var colors: SceneColors { scene.colors[min(max(coloring, 0), scene.colors.count - 1)] }
    var image: String { "Card-\(scene.rawValue)-\(min(max(coloring, 0), 5) + 1)" }

    /// The same picture with another look. It never lands on the one it had.
    func shuffled() -> CardLook {
        var next = self
        repeat {
            next.coloring = Int.random(in: 0..<scene.colors.count)
            next.lettering = CardLettering.allCases.randomElement() ?? lettering
            next.sky = CardSky.allCases.randomElement() ?? sky
            next.isCentered = .random()
            next.isFlipped = .random()
        } while next == self || next.coloring == coloring
        return next
    }
}

/// Birds, clouds or stars in a picture's open sky.
struct CardSkyShape: Shape {
    let look: CardLook

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for place in look.scene.openSky {
            let x = place.x, y = place.y, k = place.size
            func at(_ dx: CGFloat, _ dy: CGFloat) -> CGPoint { CGPoint(x: x + dx * k, y: y + dy * k) }
            switch look.sky {
            case .clear: break
            case .birds:
                path.move(to: at(-46, -16))
                path.addQuadCurve(to: at(0, 0), control: at(-20, -30))
                path.addQuadCurve(to: at(46, -16), control: at(20, -30))
            case .stars:
                path.move(to: at(0, -26))
                path.addQuadCurve(to: at(26, 0), control: at(4, -4))
                path.addQuadCurve(to: at(0, 26), control: at(4, 4))
                path.addQuadCurve(to: at(-26, 0), control: at(-4, 4))
                path.addQuadCurve(to: at(0, -26), control: at(-4, -4))
                path.closeSubpath()
            case .clouds:
                path.move(to: at(-70, 22))
                path.addCurve(to: at(-44, -8), control1: at(-92, 22), control2: at(-84, -14))
                path.addCurve(to: at(16, -18), control1: at(-38, -46), control2: at(6, -48))
                path.addCurve(to: at(48, 2), control1: at(34, -30), control2: at(54, -16))
                path.addCurve(to: at(66, 22), control1: at(78, -2), control2: at(84, 22))
                path.closeSubpath()
            }
        }
        return path
    }
}

/// The typefaces come with the app and are registered the first time a card is
/// drawn, so nothing has to be listed in Info.
enum CardFonts {
    static let ready: Void = {
        for name in CardLettering.allCases.map(\.typeface) {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }()

    static func width(_ words: String, _ typeface: String?) -> CGFloat {
        _ = ready
        let font = typeface.flatMap { CardPlatformFont(name: $0, size: 100) } ?? CardPlatformFont.systemFont(ofSize: 100, weight: typeface == nil ? .semibold : .black)
        return (words as NSString).size(withAttributes: [.font: font]).width
    }

    static func font(_ typeface: String, _ size: CGFloat) -> Font {
        _ = ready
        return CardPlatformFont(name: typeface, size: size) == nil ? .system(size: size, weight: .black) : .custom(typeface, fixedSize: size)
    }
}
