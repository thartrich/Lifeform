import SwiftUI
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// The post before anyone else sees it: their words, and the card under them.
/// Everything can be changed here, and nothing goes anywhere until they choose
/// where.
struct ShareSeasonView: View {
    let season: Season

    @State private var draft: CardDraft
    @State private var finished: SharedCard?
    @State private var isWriting = false
    /// The post before Apple Intelligence wrote another.
    @State private var earlierPost: String?
    /// Whether they came back to a card they'd begun.
    private let isReturning: Bool
    @State private var copied: String?
    @State private var isSending = false

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    init(season: Season) {
        self.season = season
        let kept = CardDraft.kept(for: season)
        isReturning = kept != nil
        _draft = State(initialValue: kept ?? CardDraft(season))
    }

    private var isOver: Bool { season.endedAt != nil }
    /// Only a picture of the card as it is now.
    private var card: SharedCard? { finished?.face == draft.face && !draft.face.words.isEmpty ? finished : nil }

    var body: some View {
        Group {
            #if os(macOS)
            screen
            #else
            NavigationStack {
                screen
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    }
            }
            #endif
        }
        .environment(\.screenHost, .sheet)
        .tint(Theme.tealLabel)
        #if os(macOS)
        .frame(width: 940, height: 720)
        #else
        .sheet(isPresented: $isSending) { if let card { ShareSheet(png: card.png) } }
        #endif
        .task { if !isReturning { await write(changesLook: true) } }
        .task(id: draft.face) {
            // Waits for a pause in typing.
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled, !draft.face.words.isEmpty else { return }
            finished = SharedCard(draft.face)
        }
        .onChange(of: draft) { draft.keep(for: season) }
    }

    private var screen: some View {
        ScrollView {
            #if os(macOS)
            HStack(alignment: .top, spacing: 36) {
                post(width: 400)
                VStack(alignment: .leading, spacing: 26) {
                    looks
                    wording
                    sending
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 12)
            #else
            VStack(alignment: .leading, spacing: 28) {
                post(width: 310).frame(maxWidth: .infinity)
                Text("Your words are copied when you share. Some apps take only the picture, and then you can paste them in.")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
                looks
                wording
            }
            .column()
            #endif
        }
        .modifier(ScreenBars("Share your season") { share })
    }

    // MARK: The post

    /// It looks the way it will in a post, words first.
    private func post(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                TextField("What do you want to say?", text: Binding { draft.post } set: { draft.post = String($0.prefix(CardDraft.longestPost)) },
                          prompt: Text("What do you want to say?"), axis: .vertical)
                    .textFieldStyle(.plain)
                    .labelsHidden()
                    .font(.lfBody)
                    .lineLimit(2...12)
                writing
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            preview(width: width).padding([.horizontal, .bottom], 10)
        }
        .frame(width: width + 20)
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Theme.line, lineWidth: 1))
    }

    @ViewBuilder
    private var writing: some View {
        if isWriting {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Finding a few words").font(.lfCallout).foregroundStyle(.secondary)
            }
        } else if let earlierPost {
            Button("Go back to my words") {
                draft.post = earlierPost
                self.earlierPost = nil
            }
            .buttonStyle(.plain)
            .font(.lfCallout)
            .foregroundStyle(Theme.tealLabel)
        } else if CardWriter.canWrite(about: draft.face.words) {
            Button("Suggest other words") { Task { await write(changesLook: false) } }
                .buttonStyle(.plain)
                .font(.lfCallout)
                .foregroundStyle(Theme.tealLabel)
        }
    }

    @ViewBuilder
    private func preview(width: CGFloat) -> some View {
        #if os(macOS)
        if let card {
            ShareCardPreview(face: draft.face, width: width).draggable(card)
        } else {
            ShareCardPreview(face: draft.face, width: width)
        }
        #else
        ShareCardPreview(face: draft.face, width: width)
        #endif
    }

    /// Asks Apple Intelligence for a post, and a look the first time. Whatever
    /// they've changed while it was thinking stays theirs.
    private func write(changesLook: Bool) async {
        guard !isWriting, CardWriter.canWrite(about: draft.face.words) else { return }
        let before = draft
        isWriting = true
        defer { isWriting = false }
        guard let idea = await CardWriter.draft(from: before, area: season.home, isOver: isOver), !Task.isCancelled else { return }
        withAnimation(.easeInOut(duration: 0.3)) {
            if draft.post == before.post, idea.post != before.post {
                if !changesLook { earlierPost = before.post }
                draft.post = idea.post
            }
            if changesLook, draft.face.look == before.face.look { draft.face.look = idea.look }
        }
    }

    // MARK: The look

    private var looks: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("The card").eyebrow()
                Spacer(minLength: 12)
                Button("Shuffle", systemImage: "shuffle") {
                    withAnimation(.easeInOut(duration: 0.25)) { draft.face.look = draft.face.look.shuffled() }
                }
                .buttonStyle(OutlineButtonStyle(isSmall: true))
                .accessibilityHint("Gives the same picture another look")
            }
            ScrollView(.horizontal) {
                HStack(spacing: 10) { ForEach(CardScene.allCases) { picture($0) } }.padding(3)
            }
            .scrollIndicators(.hidden)
            colorings
            choice("Lettering") {
                Picker("Lettering", selection: $draft.face.look.lettering) {
                    ForEach(CardLettering.allCases) { Text($0.title).tag($0) }
                }
            }
            choice("Sky") {
                Picker("Sky", selection: $draft.face.look.sky) {
                    ForEach(CardSky.allCases) { Text($0.title).tag($0) }
                }
            }
            choice("Words") {
                Picker("Words", selection: $draft.face.look.isCentered) {
                    Text("Centered").tag(true)
                    Text("At the left").tag(false)
                }
            }
            Toggle("Turn the picture around", isOn: $draft.face.look.isFlipped).font(.lfBodyMedium)
        }
    }

    private func picture(_ scene: CardScene) -> some View {
        let isOn = draft.face.look.scene == scene
        return Button {
            guard !isOn else { return }
            draft.face.look = CardLook(scene)
        } label: {
            Image(CardLook(scene).image)
                .resizable()
                .frame(width: 64, height: 80)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(isOn ? Theme.tealLabel : Color.clear, lineWidth: 2).padding(-3))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(scene.title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var colorings: some View {
        HStack(spacing: 10) {
            Text("Colors").font(.lfBodyMedium)
            Spacer(minLength: 0)
            ForEach(Array(draft.face.look.scene.colors.enumerated()), id: \.offset) { index, colors in
                let isOn = draft.face.look.coloring == index
                Button { draft.face.look.coloring = index } label: {
                    ZStack {
                        Circle().fill(colors.first)
                        Circle().fill(colors.second).frame(width: 12, height: 12)
                    }
                    .frame(width: 26, height: 26)
                    .overlay(Circle().stroke(isOn ? Theme.tealLabel : Color.clear, lineWidth: 2).padding(-3))
                    .padding(.vertical, 9)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(colors.name)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    private func choice<Choices: View>(_ title: String, @ViewBuilder picker: () -> Choices) -> some View {
        HStack(spacing: 12) {
            Text(title).font(.lfBodyMedium)
            Spacer(minLength: 0)
            picker().labelsHidden().fixedSize()
        }
    }

    private var wording: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("On the card").eyebrow()
            LineField(label: "Title", prompt: "A few words", text: limited(\.title, CardWords.longestTitle))
            LineField(label: isOver ? "What changed?" : "Your line", prompt: isOver ? "In your own words" : "How you want to feel, or leave it empty",
                      text: limited(\.line, CardWords.longestLine))
            LineField(label: "Along the bottom", prompt: "How long it might last, or leave it empty", text: limited(\.ending, CardWords.longestEnding))
            Text("People see your post and this card, and nothing else from Lifeform. Your season stays as you wrote it.")
                .font(.lfCallout)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
        }
    }

    private func limited(_ part: WritableKeyPath<CardWords, String>, _ longest: Int) -> Binding<String> {
        Binding { draft.face.words[keyPath: part] } set: { draft.face.words[keyPath: part] = String($0.prefix(longest)) }
    }

    // MARK: Sharing

    #if os(iOS)
    /// Some apps take only the picture, so the words are copied on the way.
    private var share: some View {
        Button("Share") {
            guard card != nil else { return }
            if !draft.post.trimmed.isEmpty { UIPasteboard.general.string = draft.post.trimmed }
            isSending = true
        }
        .disabled(card == nil)
    }
    #else
    @ViewBuilder
    private var share: some View {
        if let card {
            ShareLink(item: card, preview: SharePreview(draft.face.words.title, image: Image(decorative: card.picture, scale: 1))) { Text("Share") }
        } else {
            Button("Share") {}.disabled(true)
        }
    }

    /// LinkedIn isn't in the Mac's share menu, and its website takes a picture
    /// as a file, so the two parts go by hand.
    private var sending: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("For LinkedIn").eyebrow()
            WrapLayout(spacing: 10) {
                Button(copied == draft.post ? "Copied" : "Copy my words") {
                    NSPasteboard.general.clearContents()
                    if NSPasteboard.general.setString(draft.post, forType: .string) { copied = draft.post }
                }
                .disabled(draft.post.trimmed.isEmpty)
                Button("Show the picture in Finder") {
                    guard let card else { return }
                    let file = FileManager.default.temporaryDirectory.appendingPathComponent(SharedCard.fileName)
                    guard (try? card.png.write(to: file, options: .atomic)) != nil else { return }
                    NSWorkspace.shared.activateFileViewerSelecting([file])
                }
                .disabled(card == nil)
                Button("Open LinkedIn") {
                    if let url = URL(string: "https://www.linkedin.com/feed/") { openURL(url) }
                }
            }
            .buttonStyle(OutlineButtonStyle(isSmall: true))
            Text("Start a post there, paste your words, and drag the picture in from Finder.")
                .font(.lfCallout)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
        }
    }
    #endif
}

#if os(iOS)
/// The system's share sheet with the picture alone. Adding the words to it
/// would hide apps that take only pictures.
private struct ShareSheet: UIViewControllerRepresentable {
    let png: Data

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [UIImage(data: png) as Any], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
#endif
