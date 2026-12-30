import SwiftUI
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// White and black. Everything visual is tuned here.
enum Theme {
    /// Black in light mode, white in dark mode. Titles, buttons and icons.
    static let ink = adaptive(light: 0, dark: 1)
    /// The color that sits on top of ink, such as a button's label.
    static let onInk = adaptive(light: 1, dark: 0)
    /// Hairlines around cards and fields.
    static let line = adaptive(light: 0.88, dark: 0.23)
    /// Color appears only in graphs.
    static let graph = Color(red: 0.36, green: 0.59, blue: 0.64)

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

    private static func adaptive(light: CGFloat, dark: CGFloat) -> Color {
        #if os(iOS)
        Color(uiColor: UIColor { UIColor(white: $0.userInterfaceStyle == .dark ? dark : light, alpha: 1) })
        #else
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSColor(white: isDark ? dark : light, alpha: 1)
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
        Appearance(rawValue: UserDefaults.standard.string(forKey: SettingsKey.appearance) ?? "") ?? .system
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

// MARK: - Buttons and toggles

/// Solid black on white, or solid white on black.
struct InkButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.lfBodyMedium)
            .foregroundStyle(Theme.onInk)
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .background(Theme.ink, in: Capsule())
            .contentShape(Capsule())
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.3)
    }
}

/// The second choice beside an ink button.
struct OutlineButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.lfBodyMedium)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 20)
            .padding(.vertical, 11)
            .overlay(Capsule().strokeBorder(Theme.line, lineWidth: 1))
            .contentShape(Capsule())
            .opacity(isEnabled ? (configuration.isPressed ? 0.6 : 1) : 0.3)
    }
}

extension ButtonStyle where Self == InkButtonStyle {
    static var ink: InkButtonStyle { InkButtonStyle() }
}

extension ButtonStyle where Self == OutlineButtonStyle {
    static var outline: OutlineButtonStyle { OutlineButtonStyle() }
}

/// A black and white switch. The system switch keeps a white knob, which
/// disappears on a white track in dark mode.
struct InkToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Spacer(minLength: 12)
            Button {
                withAnimation(.snappy(duration: 0.2)) { configuration.isOn.toggle() }
            } label: {
                Capsule()
                    .fill(configuration.isOn ? Theme.ink : Color.secondary.opacity(0.3))
                    .frame(width: 50, height: 30)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle()
                            .fill(configuration.isOn ? Theme.onInk : Color.white)
                            .padding(3)
                    }
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch)
        }
    }
}

// MARK: - Shared pieces

struct Paper: View {
    var body: some View { Theme.paper.ignoresSafeArea() }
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

/// One choice in a short list, outlined in ink when it's picked.
struct ChoiceRow: View {
    let title: String
    let detail: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.lfBodyMedium)
                    Text(detail)
                        .font(.lfCallout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 12)
                if isOn { Image(systemName: "checkmark").fontWeight(.medium) }
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .overlay(RoundedRectangle(cornerRadius: 15)
                .strokeBorder(isOn ? Theme.ink : Theme.line, lineWidth: isOn ? 1.5 : 1))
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
struct BreathingCircle: View {
    @State private var expanded = false

    var body: some View {
        Circle()
            .fill(
                RadialGradient(colors: [Theme.ink.opacity(0.28), Theme.ink.opacity(0.05)],
                               center: .center, startRadius: 4, endRadius: 110)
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
    var body: some View {
        Text(text)
            .font(.lfLabel)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .overlay(Capsule().strokeBorder(Theme.line, lineWidth: 1))
            .foregroundStyle(Theme.ink)
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
