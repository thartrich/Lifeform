import SwiftUI

/// A small picture of Lifeform on a wallpaper, in light, dark, or half of each.
/// On the Mac it's the window, close up. On iPhone it's the screen, lifted.
struct AppearancePreview: View {
    let option: Appearance
    let style: Style

    #if os(macOS)
    static let size = CGSize(width: 96, height: 64), corner: CGFloat = 9
    #else
    static let size = CGSize(width: 70, height: 150), corner: CGFloat = 13
    #endif

    var body: some View {
        Canvas { context, size in
            if option != .dark { draw(PreviewColors.light, in: context, size, from: 0) }
            if option != .light { draw(PreviewColors.dark, in: context, size, from: option == .system ? size.width / 2 : 0) }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipShape(RoundedRectangle(cornerRadius: Self.corner))
        .overlay(RoundedRectangle(cornerRadius: Self.corner).strokeBorder(Color.gray.opacity(0.4), lineWidth: 0.5))
        .accessibilityHidden(true)
    }

    /// One look, from `left` to the trailing edge.
    private func draw(_ colors: PreviewColors, in context: GraphicsContext, _ size: CGSize, from left: CGFloat) {
        var half = context
        half.clip(to: Path(CGRect(x: left, y: 0, width: size.width - left, height: size.height)))
        PreviewWallpaper(colors: colors).draw(in: half, size)
        #if os(macOS)
        let screen = PreviewScreen(colors: colors, isWarm: style == .warm, size: CGSize(width: 100, height: 66), corner: 5)
        screen.drawMac(in: half, at: CGPoint(x: 20, y: 21), scale: 1.4)
        #else
        half.draw(Text(verbatim: "9:41").font(.system(size: 17, weight: .semibold)).foregroundStyle(colors.clock),
                  at: CGPoint(x: size.width / 2, y: 27))
        let screen = PreviewScreen(colors: colors, isWarm: style == .warm, size: CGSize(width: 64, height: 150), corner: 9)
        screen.drawPhone(in: half, at: CGPoint(x: 7, y: 52), scale: 0.875)
        #endif
    }
}

// MARK: - Colors

/// Every color in the picture, fixed, so Dark looks dark while the app is light.
private struct PreviewColors {
    var isDark: Bool
    // The wallpaper
    var sky: [Color], sun: Color, glow: Double
    var folds: [[Color]]
    var edge: Color, edgeStrength: Double, shade: Double
    var clock: Color
    // Lifeform
    var macPaper: Color, phonePaper: Color, sidebar: Color
    var ink: Color, words: Color, line: Color, teal: Color, chosen: Color, button: Color

    /// The filled teal, the same in light and dark.
    static let fill = hex(0x336170)

    static let light = PreviewColors(
        isDark: false,
        sky: [hex(0xDCCBAE), hex(0xCDB089)], sun: hex(0xEFE2C6), glow: 0.75,
        folds: [[hex(0xD9C6AC), hex(0xC2A17A)], [hex(0xCFC2B4), hex(0xA88F7C)], [hex(0xC0CBCA), hex(0x86A3A9)],
                [hex(0x9DB4B8), hex(0x5F8088)], [hex(0x7F9BA2), hex(0x456069)]],
        edge: hex(0xFBF6EA), edgeStrength: 0.38, shade: 0.16,
        clock: hex(0x2B3A40),
        macPaper: .white, phonePaper: .white, sidebar: hex(0xF1F2F3),
        ink: hex(0x1B1B1D), words: hex(0xB9BBBF), line: Color.black.opacity(0.13),
        teal: fill, chosen: fill.opacity(0.15), button: hex(0xEEEFF0))

    static let dark = PreviewColors(
        isDark: true,
        sky: [hex(0x161D24), hex(0x2E2C33)], sun: hex(0xA8946C), glow: 0.4,
        folds: [[hex(0x453E41), hex(0x26262D)], [hex(0x36404B), hex(0x1D252E)], [hex(0x2F4A54), hex(0x18242C)],
                [hex(0x263F4A), hex(0x131D24)], [hex(0x1F333D), hex(0x0E151A)]],
        edge: hex(0xA9C0C6), edgeStrength: 0.22, shade: 0.32,
        clock: .white,
        macPaper: hex(0x1E1E1E), phonePaper: .black, sidebar: hex(0x2A2B2D),
        ink: .white, words: hex(0x6D6F74), line: Color.white.opacity(0.2),
        teal: hex(0x85B8C7), chosen: hex(0x85B8C7).opacity(0.2), button: hex(0x2A2B2D))

    private static func hex(_ value: Int) -> Color {
        Color(red: Double(value >> 16 & 255) / 255, green: Double(value >> 8 & 255) / 255, blue: Double(value & 255) / 255)
    }
}

// MARK: - Wallpaper

/// Folds of sand and water under a low sun, drawn for Lifeform. Everything about
/// the wallpaper is here and in its colors, so it's easy to swap for another.
private struct PreviewWallpaper {
    let colors: PreviewColors

    /// The top edge of one fold, in shares of the picture's width and height.
    private struct Fold {
        let start: CGFloat, control1: CGPoint, control2: CGPoint, end: CGFloat
        var top: CGFloat { min(start, end, control1.y, control2.y) }
    }

    private static let folds: [Fold] = [
        Fold(start: 0.16, control1: CGPoint(x: 0.22, y: -0.04), control2: CGPoint(x: 0.50, y: 0.52), end: 0.06),
        Fold(start: 0.42, control1: CGPoint(x: 0.26, y: 0.10), control2: CGPoint(x: 0.60, y: 0.60), end: 0.20),
        Fold(start: 0.44, control1: CGPoint(x: 0.34, y: 0.76), control2: CGPoint(x: 0.58, y: 0.22), end: 0.42),
        Fold(start: 0.74, control1: CGPoint(x: 0.28, y: 0.46), control2: CGPoint(x: 0.66, y: 0.92), end: 0.52),
        Fold(start: 0.80, control1: CGPoint(x: 0.36, y: 1.08), control2: CGPoint(x: 0.70, y: 0.60), end: 0.88),
    ]

    func draw(in context: GraphicsContext, _ size: CGSize) {
        let w = size.width, h = size.height, long = max(w, h)
        context.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)),
                     with: .linearGradient(Gradient(colors: colors.sky), startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.6)))
        let sun = CGPoint(x: w * 0.70, y: h * 0.16), reach = long * 0.36
        let glow = Gradient(stops: [.init(color: colors.sun.opacity(colors.glow), location: 0),
                                    .init(color: colors.sun.opacity(colors.glow * 0.55), location: 0.35),
                                    .init(color: colors.sun.opacity(0), location: 1)])
        context.fill(Path(ellipseIn: CGRect(x: sun.x - reach, y: sun.y - reach, width: reach * 2, height: reach * 2)),
                     with: .radialGradient(glow, center: sun, startRadius: 0, endRadius: reach))
        let edge = Gradient(stops: [.init(color: colors.edge.opacity(colors.edgeStrength * 0.4), location: 0),
                                    .init(color: colors.edge.opacity(colors.edgeStrength), location: 0.55),
                                    .init(color: colors.edge.opacity(colors.edgeStrength * 0.6), location: 1)])
        for (fold, fill) in zip(Self.folds, colors.folds) {
            var top = Path()
            top.move(to: CGPoint(x: 0, y: fold.start * h))
            top.addCurve(to: CGPoint(x: w, y: fold.end * h),
                         control1: CGPoint(x: fold.control1.x * w, y: fold.control1.y * h),
                         control2: CGPoint(x: fold.control2.x * w, y: fold.control2.y * h))
            var body = top
            body.addLine(to: CGPoint(x: w, y: h * 1.3))
            body.addLine(to: CGPoint(x: 0, y: h * 1.3))
            body.closeSubpath()
            var shadow = context
            shadow.addFilter(.blur(radius: h * 0.035))
            shadow.fill(body, with: .color(Color.black.opacity(colors.shade)))
            context.fill(body, with: .linearGradient(Gradient(colors: fill),
                                                     startPoint: CGPoint(x: w * 0.62, y: (fold.top + 0.08) * h),
                                                     endPoint: CGPoint(x: w * 0.38, y: (fold.top + 0.62) * h)))
            context.stroke(top, with: .linearGradient(edge, startPoint: .zero, endPoint: CGPoint(x: w, y: 0)),
                           lineWidth: long * 0.006)
        }
    }
}

// MARK: - Lifeform

/// Lifeform in miniature, open on Today. Words are bars, except the mark.
private struct PreviewScreen {
    let colors: PreviewColors
    let isWarm: Bool
    let size: CGSize
    let corner: CGFloat

    private var frame: CGRect { CGRect(x: 0, y: 0, width: size.width, height: size.height) }

    /// The window: its buttons, the sidebar, and the start of Today.
    func drawMac(in context: GraphicsContext, at origin: CGPoint, scale: CGFloat) {
        let inside = begin(context, at: origin, scale: scale, paper: colors.macPaper)
        bar(inside, 1.6, 1.6, 25, size.height - 3.2, colors.sidebar, radius: 3.8)
        let buttons = [Color(red: 1, green: 0.37, blue: 0.34), Color(red: 1, green: 0.74, blue: 0.18), Color(red: 0.16, green: 0.78, blue: 0.25)]
        for (i, color) in buttons.enumerated() { dot(inside, 5.6 + CGFloat(i) * 4.6, 6, 1.55, color) }
        bar(inside, 3.4, 11.6, 21.4, 5.6, colors.chosen, radius: 1.8)
        dot(inside, 6.4, 14.4, 1.4, colors.teal)
        bar(inside, 9.6, 13.5, 9, 1.8, colors.ink)
        dot(inside, 6.4, 21.4, 1.4, colors.words)
        bar(inside, 9.6, 20.5, 7, 1.8, colors.words)
        dot(inside, 6.4, 29.4, 1.4, colors.teal)
        bar(inside, 9.6, 28.5, 7, 1.8, colors.words)
        mark(inside, x: 43, y: 15, width: 9)
        outline(inside, 33, 27, 60, 18, radius: 4.4, width: 0.7)
        finish(context, at: origin, scale: scale)
    }

    /// The screen: the bar at its top, the greeting, the field and the practice.
    func drawPhone(in context: GraphicsContext, at origin: CGPoint, scale: CGFloat) {
        let inside = begin(context, at: origin, scale: scale, paper: colors.phonePaper)
        dot(inside, 8.6, 10, 3.4, Color(red: 0.79, green: 0.56, blue: 0.31))
        dot(inside, 8.6, 9, 1.2, .white)
        bar(inside, 6.4, 10.8, 4.4, 1.6, .white)
        bar(inside, 26, 9, 12, 2.2, colors.ink)
        dot(inside, 55.4, 10, 3.4, colors.button)
        ring(inside, 55.4, 10, 1.3, colors.ink, width: 0.7)
        mark(inside, x: 24.5, y: 28, width: 15)
        bar(inside, 12, 43, 40, 4.4, colors.ink)
        outline(inside, 6, 55, 52, 24, radius: 6, width: 0.8)
        bar(inside, 10.5, 60.5, 32, 2.4, colors.words)
        ring(inside, 12.4, 72, 2, colors.words, width: 0.8)
        dot(inside, 51.6, 72, 3.4, PreviewColors.fill)
        outline(inside, 6, 85, 21, 7, radius: 3.5, width: 0.8)
        bar(inside, 10, 87.4, 13, 2.2, colors.teal)
        bar(inside, 37, 87.4, 15, 2.2, colors.words)
        dot(inside, 56, 88.5, 1.7, colors.teal)
        finish(context, at: origin, scale: scale)
    }

    // MARK: Pieces

    /// The shadow and the page, then a place to draw that stays inside it.
    private func begin(_ context: GraphicsContext, at origin: CGPoint, scale: CGFloat, paper: Color) -> GraphicsContext {
        let page = Path(roundedRect: frame, cornerRadius: corner)
        var inside = placed(context, origin, scale)
        var shadow = inside
        shadow.addFilter(.blur(radius: 2.6))
        shadow.fill(page.applying(CGAffineTransform(translationX: 0, y: 2)), with: .color(Color.black.opacity(0.42)))
        inside.clip(to: page)
        let warm = Gradient(colors: Style.warmColors(dark: colors.isDark))
        inside.fill(page, with: isWarm
                    ? .linearGradient(warm, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)) : .color(paper))
        return inside
    }

    /// A hairline around the page.
    private func finish(_ context: GraphicsContext, at origin: CGPoint, scale: CGFloat) {
        let rim = Path(roundedRect: frame.insetBy(dx: 0.2, dy: 0.2), cornerRadius: corner - 0.2)
        let color = colors.isDark ? Color.white.opacity(0.27) : Color.black.opacity(0.13)
        placed(context, origin, scale).stroke(rim, with: .color(color), lineWidth: 0.4)
    }

    private func placed(_ context: GraphicsContext, _ origin: CGPoint, _ scale: CGFloat) -> GraphicsContext {
        var context = context
        context.translateBy(x: origin.x, y: origin.y)
        context.scaleBy(x: scale, y: scale)
        return context
    }

    private func bar(_ context: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat,
                     _ color: Color, radius: CGFloat? = nil) {
        context.fill(Path(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: radius ?? height / 2),
                     with: .color(color))
    }

    private func outline(_ context: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat,
                         radius: CGFloat, width lineWidth: CGFloat) {
        context.stroke(Path(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: radius),
                       with: .color(colors.line), lineWidth: lineWidth)
    }

    private func dot(_ context: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ color: Color) {
        context.fill(circle(x, y, radius), with: .color(color))
    }

    private func ring(_ context: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ color: Color, width: CGFloat) {
        context.stroke(circle(x, y, radius), with: .color(color), lineWidth: width)
    }

    private func circle(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }

    private func mark(_ context: GraphicsContext, x: CGFloat, y: CGFloat, width: CGFloat) {
        let box = CGRect(x: x, y: y, width: width, height: width / LifeformMark.aspectRatio)
        context.fill(LifeformMark().path(in: box), with: .color(colors.teal))
    }
}
