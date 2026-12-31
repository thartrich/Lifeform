import CoreTransferable
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// The words on a share card, and nothing more. Changing them changes only the card.
struct CardWords: Equatable, Codable {
    var title = ""
    var line = ""
    var ending = ""

    static let longestTitle = 40, longestLine = 120, longestEnding = 40

    /// Starts from the season's name and declaration. How it has felt, what's
    /// on its pages and other people are never brought in.
    init(_ season: Season) {
        let home = season.home.map { AreaStore.shared.name(of: $0) } ?? ""
        title = String((season.name.trimmed.isEmpty ? home : season.name.trimmed).prefix(Self.longestTitle))
        line = String(season.lookingOutFor.trimmed.prefix(Self.longestLine))
        ending = season.endedAt == nil ? Self.until(season.roughEnd.trimmed) : "A season, finished"
    }

    /// "Until March", or the end just as they said it.
    static func until(_ end: String) -> String {
        let isMonth = Calendar.current.monthSymbols.contains { end.lowercased().hasPrefix($0.lowercased()) }
        return String((isMonth ? "Until \(end)" : end).prefix(longestEnding))
    }

    var isEmpty: Bool { title.trimmed.isEmpty && line.trimmed.isEmpty }
    /// What VoiceOver reads.
    var spoken: String { [title, line, ending].map(\.trimmed).filter { !$0.isEmpty }.joined(separator: ". ") }
}

/// One card, words and look.
struct ShareFace: Equatable, Codable {
    var words: CardWords
    var look: CardLook
}

/// The card, always drawn at the size it's shared: 1080 by 1350, the tallest
/// picture LinkedIn shows without cropping.
struct ShareCard: View {
    let face: ShareFace

    static let size = CGSize(width: 1080, height: 1350)
    /// In the picture's own pixels, so the preview and the picture match.
    static let corner: CGFloat = 30

    var body: some View {
        let words = face.words, look = face.look, style = look.lettering, colors = look.colors
        let line = CardFit(words.line, sizes: 40...54, lineHeight: 1.16, width: 900, height: 150, lines: 3) { CardFonts.width($0, nil) }
        let lineTall = CGFloat(line.lines.count) * line.size * 1.16
        let title = CardFit(style.isUppercase ? words.title.uppercased() : words.title, sizes: 48...style.largest,
                            lineHeight: style.lineHeight, width: 910,
                            height: look.scene.room - lineTall - (line.lines.isEmpty ? 0 : 22), lines: 3) { CardFonts.width($0, style.typeface) }
        ZStack {
            picture
            VStack(spacing: 0) {
                lines(title, style.lineHeight, CardFonts.font(style.typeface, title.size))
                if !line.lines.isEmpty {
                    lines(line, 1.16, .system(size: line.size, weight: .semibold)).padding(.top, 22)
                }
                Spacer(minLength: 0)
                HStack(spacing: 16) {
                    Text(verbatim: words.ending.trimmed).minimumScaleFactor(0.6)
                    Spacer(minLength: 0)
                    LifeformMark().fill(SceneColors.pale).frame(width: 84, height: 62)
                    Text(verbatim: "Lifeform").fixedSize()
                }
                .font(.system(size: 42, weight: .semibold))
                .lineLimit(1)
                .foregroundStyle(SceneColors.pale)
            }
            .foregroundStyle(colors.ink)
            .padding(.top, 76)
            .padding(.bottom, 46)
            .padding(.horizontal, 80)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipShape(RoundedRectangle(cornerRadius: Self.corner))
        .environment(\.layoutDirection, .leftToRight)
    }

    /// The drawing and its sky turn around together. The words never do.
    private var picture: some View {
        let look = face.look
        return ZStack {
            Image(look.image).resizable()
            switch look.sky {
            case .birds: CardSkyShape(look: look).stroke(look.colors.ink, style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))
            default: CardSkyShape(look: look).fill(look.scene == .garden ? look.colors.second : SceneColors.pale)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .scaleEffect(x: look.isFlipped ? -1 : 1, y: 1)
    }

    /// Each line is placed by itself, since these typefaces leave too much
    /// space between their own.
    private func lines(_ fit: CardFit, _ lineHeight: CGFloat, _ font: Font) -> some View {
        VStack(alignment: face.look.isCentered ? .center : .leading, spacing: 0) {
            ForEach(Array(fit.lines.enumerated()), id: \.offset) { _, line in
                Text(verbatim: line).font(font).lineLimit(1).fixedSize().frame(height: fit.size * lineHeight)
            }
        }
        .frame(maxWidth: .infinity, alignment: face.look.isCentered ? .center : .leading)
    }
}

/// The card on screen, at any width.
struct ShareCardPreview: View {
    let face: ShareFace
    let width: CGFloat

    var body: some View {
        let scale = width / ShareCard.size.width
        ShareCard(face: face)
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: width, height: ShareCard.size.height * scale, alignment: .topLeading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Your card. \(face.words.spoken)")
            .accessibilityAddTraits(.isImage)
    }
}

/// The finished picture, ready to hand to another app.
struct SharedCard: Transferable {
    let face: ShareFace
    let png: Data
    let picture: CGImage

    static let fileName = "Lifeform season.png"

    @MainActor
    init?(_ face: ShareFace) {
        let renderer = ImageRenderer(content: ShareCard(face: face))
        renderer.scale = 1
        guard let picture = renderer.cgImage else { return nil }
        let data = NSMutableData()
        guard let file = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(file, picture, nil)
        guard CGImageDestinationFinalize(file) else { return nil }
        self.face = face
        self.picture = picture
        png = data as Data
    }

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { (card: SharedCard) in card.png }
            .suggestedFileName(fileName)
    }
}
