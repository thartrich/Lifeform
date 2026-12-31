import SwiftUI
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// White and black, with muddy teal buttons. Everything visual is tuned here.
enum Theme {
    /// The fill of every button, with white on top. The same in light and dark.
    static let teal = Color(red: 0.20, green: 0.38, blue: 0.44)
    /// Teal for buttons without a fill. Lighter in dark mode so it stays readable.
    static let tealLabel = adaptive(light: (0.20, 0.38, 0.44), dark: (0.52, 0.72, 0.78))

    /// Black in light mode, white in dark mode. Titles and text.
    static let ink = adaptive(light: 0, dark: 1)
    /// Hairlines around cards and fields.
    /// See-through, so they show on the Warm background too.
    static var line: Color {
        #if os(iOS)
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 1, alpha: 0.23) : UIColor(white: 0, alpha: 0.12) })
        #else
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                ? NSColor(white: 1, alpha: 0.13) : NSColor(white: 0, alpha: 0.12)
        })
        #endif
    }
    /// The light grey outline of the field on Today, the same in use or not.
    static var fieldLine: Color {
        #if os(iOS)
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 1, alpha: 0.25) : UIColor(white: 0, alpha: 0.15) })
        #else
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                ? NSColor(white: 1, alpha: 0.17) : NSColor(white: 0, alpha: 0.15)
        })
        #endif
    }
    /// The bars in graphs.
    static let graph = Color(red: 0.36, green: 0.59, blue: 0.64)

    /// The mark's colors, from the light and dark app icons.
    static let markSun = adaptive(light: (0.910, 0.725, 0.392), dark: (0.929, 0.800, 0.561))
    static let markWater = adaptive(light: (0.369, 0.592, 0.643), dark: (0.561, 0.702, 0.729))
    static let markLoop = adaptive(light: (0.122, 0.220, 0.275), dark: (0.949, 0.941, 0.910))

    /// White in light mode. In dark mode it's the system's own background:
    /// black on iPhone, dark gray on the Mac.
    static var paper: Color {
        #if os(iOS)
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? .black : .white })
        #else
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .windowBackgroundColor : .white
        })
        #endif
    }

    /// Each of the first five areas has its own color. Areas people add take
    /// the next one from a second set, and keep it.
    static func area(_ name: String) -> AreaColor {
        switch name {
        case "Work": return .teal
        case "Personal": return areaColor((0.53, 0.35, 0.08), (0.80, 0.64, 0.38))
        case "Social": return areaColor((0.63, 0.28, 0.22), (0.86, 0.60, 0.54))
        case "Impact": return areaColor((0.32, 0.37, 0.61), (0.63, 0.67, 0.86))
        case "Recreation": return areaColor((0.26, 0.43, 0.25), (0.56, 0.72, 0.55))
        default:
            let added = AreaStore.shared.every.filter { !["Work", "Personal", "Social", "Impact", "Recreation"].contains($0) }
            return addedAreaColors[(added.firstIndex(of: name) ?? 0) % addedAreaColors.count]
        }
    }

    /// Colors for things that aren't an area, after the ones added areas took.
    static func other(_ index: Int) -> AreaColor {
        let added = AreaStore.shared.every.filter { !["Work", "Personal", "Social", "Impact", "Recreation"].contains($0) }
        return addedAreaColors[(added.count + index) % addedAreaColors.count]
    }

    /// For the area Ines adds in the tour, whatever this person has added.
    static var firstAdded: AreaColor { addedAreaColors[0] }

    private static let addedAreaColors: [AreaColor] = [
        areaColor((0.52, 0.32, 0.52), (0.76, 0.62, 0.76)),
        areaColor((0.17, 0.40, 0.60), (0.55, 0.70, 0.84)),
        areaColor((0.63, 0.26, 0.39), (0.86, 0.60, 0.69)),
        areaColor((0.39, 0.41, 0.15), (0.68, 0.70, 0.46)),
        areaColor((0.45, 0.36, 0.28), (0.74, 0.67, 0.60)),
        areaColor((0.36, 0.36, 0.38), (0.72, 0.72, 0.74)),
    ]

    private static func areaColor(_ fill: (Double, Double, Double), _ dark: (CGFloat, CGFloat, CGFloat)) -> AreaColor {
        AreaColor(fill: Color(red: fill.0, green: fill.1, blue: fill.2),
                  label: adaptive(light: (CGFloat(fill.0), CGFloat(fill.1), CGFloat(fill.2)), dark: dark))
    }

    private static func adaptive(light: CGFloat, dark: CGFloat) -> Color {
        adaptive(light: (light, light, light), dark: (dark, dark, dark))
    }

    private static func adaptive(light: (CGFloat, CGFloat, CGFloat), dark: (CGFloat, CGFloat, CGFloat)) -> Color {
        #if os(iOS)
        Color(uiColor: UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
        #else
        Color(nsColor: NSColor(name: nil) { appearance in
            let c = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 1)
        })
        #endif
    }
}

// MARK: - Light, Dark, System

enum Appearance: String, CaseIterable, Identifiable {
    case light, dark, system

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    static var saved: Appearance {
        Appearance(rawValue: Keeping.defaults.string(forKey: SettingsKey.appearance) ?? "") ?? .system
    }

    /// Applies the choice to every open window, sheets included.
    @MainActor
    func apply() {
        #if os(iOS)
        let style: UIUserInterfaceStyle = switch self {
        case .light: .light
        case .dark: .dark
        case .system: .unspecified
        }
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows { window.overrideUserInterfaceStyle = style }
        }
        #else
        switch self {
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        case .system: NSApp.appearance = nil
        }
        #endif
    }
}

// MARK: - Minimal, Warm

/// The look behind the content, in light, dark and system alike. Warm brings
/// back the earlier design's background, breathing circle and tags.
enum Style: String, CaseIterable, Identifiable {
    case minimal, warm

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    static let softYellow = Color(red: 0.93, green: 0.80, blue: 0.56)

    /// Warm's soft fade: sand to water in light mode, deep water in dark mode.
    static func warmFade(dark: Bool) -> LinearGradient {
        LinearGradient(colors: warmColors(dark: dark), startPoint: .top, endPoint: .bottom)
    }

    static func warmColors(dark: Bool) -> [Color] {
        dark ? [Color(red: 0.129, green: 0.224, blue: 0.290), Color(red: 0.071, green: 0.125, blue: 0.165)]
             : [Color(red: 0.95, green: 0.94, blue: 0.91), Color(red: 0.84, green: 0.89, blue: 0.89)]
    }
}

// MARK: - Type

/// Type scale: medium-weight titles, regular body text with a little extra
/// leading, and small uppercase labels with generous tracking. Heavy is kept
/// for the one display title on a screen.
extension Font {
    static let lfDisplay    = Font.largeTitle.weight(.heavy)
    static let lfTitle      = Font.title2.weight(.medium)
    static let lfTitle3     = Font.title3.weight(.medium)
    static let lfBody       = Font.body
    static let lfBodyMedium = Font.body.weight(.medium)
    static let lfCallout    = Font.callout
    static let lfCaption    = Font.caption
    static let lfLabel      = Font.caption.weight(.medium)
    static let lfEyebrow    = Font.subheadline.weight(.medium)
}

extension View {
    /// Uppercase section label, e.g. "PRINCIPLES" or "INTENTION".
    func eyebrow(_ color: Color = .secondary) -> some View {
        font(.lfEyebrow)
            .textCase(.uppercase)
            .tracking(1.2)
            .foregroundStyle(color)
    }

    /// The reading column every scrolling screen shares.
    func column() -> some View {
        frame(maxWidth: 640, alignment: .leading)
            .padding(24)
            .frame(maxWidth: .infinity)
    }

    /// A quiet outlined card.
    func card() -> some View {
        padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.line, lineWidth: 1))
    }
}

// MARK: - Buttons

/// Teal Liquid Glass with a white label.
struct InkButtonStyle: ButtonStyle {
    var isSmall = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.lfBodyMedium)
            .foregroundStyle(isEnabled ? Color.white : Color.secondary)
            .padding(.horizontal, isSmall ? 18 : 22)
            .padding(.vertical, isSmall ? 8 : 12)
            .glassEffect(isEnabled ? Glass.regular.tint(Theme.teal).interactive() : Glass.regular, in: Capsule())
            .contentShape(Capsule())
    }
}

/// The second choice beside a teal button, in clear Liquid Glass.
struct OutlineButtonStyle: ButtonStyle {
    var isSmall = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.lfBodyMedium)
            .foregroundStyle(isEnabled ? Theme.tealLabel : Color.secondary)
            .padding(.horizontal, isSmall ? 18 : 22)
            .padding(.vertical, isSmall ? 8 : 12)
            .glassEffect(Glass.regular.interactive(isEnabled), in: Capsule())
            .contentShape(Capsule())
    }
}

extension ButtonStyle where Self == InkButtonStyle {
    static var ink: InkButtonStyle { InkButtonStyle() }
}

extension ButtonStyle where Self == OutlineButtonStyle {
    static var outline: OutlineButtonStyle { OutlineButtonStyle() }
}

// MARK: - Shared pieces

/// The background of every screen, in the chosen style.
struct Paper: View {
    @AppStorage(SettingsKey.style) private var style: Style = .minimal
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            Theme.paper
            if style == .warm { Style.warmFade(dark: scheme == .dark) }
        }
        .ignoresSafeArea()
    }
}

/// The soft fill of Today's cards: a very light gray on white, a slight lift
/// in dark mode, and a lighter wash over Warm's colors.
struct SoftFill: ViewModifier {
    @AppStorage(SettingsKey.style) private var style: Style = .minimal
    @Environment(\.colorScheme) private var scheme

    private var fill: Color {
        switch (style, scheme) {
        case (_, .dark): Color.white.opacity(0.07)
        case (.warm, _): Color.white.opacity(0.5)
        default: Color.black.opacity(0.035)
        }
    }

    func body(content: Content) -> some View {
        content.background(fill, in: RoundedRectangle(cornerRadius: 18))
    }
}

/// The field on Today and the card that takes its place. The outline never
/// changes: in use, the shadow deepens. A shadow hardly shows in dark mode, so
/// there the surface lifts a little too.
struct FieldSurface: ViewModifier {
    let isActive: Bool

    @AppStorage(SettingsKey.style) private var style: Style = .minimal
    @Environment(\.colorScheme) private var scheme

    private var base: Color {
        style == .warm && scheme == .dark ? Color(red: 0.10, green: 0.176, blue: 0.23) : Theme.paper
    }
    private var lift: Double {
        guard scheme == .dark else { return 0 }
        return isActive ? 0.09 : 0.04
    }
    private var shade: Double {
        if scheme == .dark { return isActive ? 0.45 : 0.2 }
        return isActive ? 0.09 : 0.04
    }

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 24)
        content
            .background(Color.white.opacity(lift), in: shape)
            .background {
                // On the shape alone, so the words inside cast nothing.
                shape.fill(base)
                    .shadow(color: .black.opacity(shade), radius: isActive ? 18 : 12, y: isActive ? 5 : 2)
            }
            .overlay(shape.strokeBorder(Theme.fieldLine, lineWidth: 1))
            .animation(.easeOut(duration: 0.2), value: isActive)
    }
}

/// Rows in an outlined card, with a hairline between them.
struct CardGroup<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            Group(subviews: content) { rows in
                ForEach(rows) { row in
                    row
                        .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                    if row.id != rows.last?.id {
                        Rectangle().fill(Theme.line).frame(height: 1)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.line, lineWidth: 1))
    }
}

/// One choice in a short list, outlined in teal when it's picked.
struct ChoiceRow: View {
    let title: String
    var detail = ""
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.lfBodyMedium)
                    if !detail.isEmpty {
                        Text(detail)
                            .font(.lfCallout)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 12)
                if isOn { Image(systemName: "checkmark").fontWeight(.medium).foregroundStyle(Theme.tealLabel) }
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .overlay(RoundedRectangle(cornerRadius: 15)
                .strokeBorder(isOn ? Theme.tealLabel : Theme.line, lineWidth: isOn ? 1.5 : 1))
            .contentShape(RoundedRectangle(cornerRadius: 15))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// A labelled text field for a line or two.
struct LineField: View {
    let label: String
    let prompt: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label).font(.lfBodyMedium)
            TextField(label, text: $text, prompt: Text(prompt), axis: .vertical)
                .textFieldStyle(.plain)
                .labelsHidden()
                .font(.lfBody)
                .lineLimit(1...5)
                .padding(14)
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.line, lineWidth: 1))
        }
    }
}

/// A slowly breathing circle: four seconds in, four seconds out.
/// Warm fills it with the soft yellow of the earlier design.
struct BreathingCircle: View {
    @AppStorage(SettingsKey.style) private var style: Style = .minimal
    @State private var expanded = false

    var body: some View {
        Circle()
            .fill(
                RadialGradient(colors: style == .warm
                               ? [Style.softYellow.opacity(0.55), Theme.teal.opacity(0.15)]
                               : [Theme.ink.opacity(0.28), Theme.ink.opacity(0.05)],
                               center: .center, startRadius: 4, endRadius: style == .warm ? 120 : 110)
            )
            .frame(width: 200, height: 200)
            .scaleEffect(expanded ? 1.0 : 0.55)
            .animation(.easeInOut(duration: 4).repeatForever(autoreverses: true), value: expanded)
            .onAppear { expanded = true }
            .accessibilityHidden(true)
    }
}

struct CapsuleTag: View {
    let text: String
    @AppStorage(SettingsKey.style) private var style: Style = .minimal

    var body: some View {
        Text(text)
            .font(.lfLabel)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(style == .warm ? Theme.tealLabel.opacity(0.12) : .clear, in: Capsule())
            .overlay(Capsule().strokeBorder(style == .warm ? .clear : Theme.line, lineWidth: 1))
            .foregroundStyle(style == .warm ? Theme.tealLabel : Theme.ink)
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
