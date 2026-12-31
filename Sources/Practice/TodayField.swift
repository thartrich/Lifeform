import SwiftUI

/// Where someone's words can go.
enum Place: String, CaseIterable, Identifiable {
    case page, note, milestone, line, form, activity

    var id: Self { self }

    var title: String {
        switch self {
        case .page: "Something to keep going with"
        case .note: "A note in Look back"
        case .milestone: "A milestone"
        case .line: "Your line for a part of life"
        case .form: "A change to your commitment"
        case .activity: "The start of an activity"
        }
    }

    var detail: String {
        switch self {
        case .page: "Its own page, and a question to begin"
        case .note: "Kept as it is, with no questions"
        case .milestone: "A moment worth marking, beside where it began"
        case .line: "On My designed life"
        case .form: "Opens Change its form, with this as the reason"
        case .activity: "With your words on the first card"
        }
    }

    var symbol: String {
        switch self {
        case .page: "arrow.right.circle"
        case .note: "book.closed"
        case .milestone: "sun.horizon"
        case .line: "circle.grid.cross"
        case .form: "leaf"
        case .activity: "book.pages"
        }
    }
}

/// The one field on Today. It takes in whatever someone has to say.
struct TodayField: View {
    @Binding var text: String
    /// Chosen ahead with the plus, or nil to choose after.
    @Binding var place: Place?
    let places: [Place]
    let dictation: Dictation
    /// Held by the screen, so a click outside the field can let go of it.
    @FocusState.Binding var isTyping: Bool
    let send: () -> Void

    @State private var id = UUID()
    #if os(macOS)
    /// Ready to type when the app opens. After that it's theirs to click.
    private static var hasOpened = false
    #endif

    private var isListening: Bool { dictation.owner == id && dictation.isListening }
    private var isEmpty: Bool { text.trimmed.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 14) {
                TextField("What's going on in your life?", text: $text, prompt: Text("What's going on in your life?"), axis: .vertical)
                    .textFieldStyle(.plain)
                    .labelsHidden()
                    .font(.lfTitle3.weight(.regular))
                    .lineLimit(2...10)
                    .focused($isTyping)
                    #if os(macOS)
                    .onSubmit(submit)
                    #else
                    .submitLabel(.send)
                    .onChange(of: text) { old, new in
                        // A growing field adds a line on return, so take it back and send.
                        guard !isListening, ReturnKey.wasPressed(from: old, to: new) else { return }
                        text = old
                        submit()
                    }
                    #endif
                HStack(spacing: 14) {
                    chooser
                    Spacer(minLength: 0)
                    if isListening { Text("Listening…").font(.lfCaption).foregroundStyle(.secondary) }
                    microphone
                    sendButton
                }
            }
            .padding(.top, 18)
            .padding(.horizontal, 18)
            .padding(.bottom, 12)
            .modifier(FieldSurface(isActive: isTyping || isListening))
            .contentShape(RoundedRectangle(cornerRadius: 24))
            .onTapGesture { isTyping = true }

            if dictation.owner == id, let message = dictation.errorMessage {
                Text(message).font(.lfCaption).foregroundStyle(.secondary).padding(.horizontal, 6)
            }
        }
        .onChange(of: dictation.transcript) { _, words in
            if dictation.owner == id { text = words }
        }
        .onDisappear { if dictation.owner == id { dictation.release() } }
        #if os(macOS)
        .onAppear {
            guard !Self.hasOpened else { return }
            Self.hasOpened = true
            isTyping = true
        }
        #endif
    }

    private func submit() {
        guard !isEmpty else { return }
        dictation.release()
        isTyping = false
        send()
    }

    private var chooser: some View {
        Menu {
            Picker("Where it goes", selection: $place) {
                Text("Choose after").tag(Place?.none)
                ForEach(places) { Label($0.title, systemImage: $0.symbol).tag(Place?.some($0)) }
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: place?.symbol ?? "plus").font(.lfTitle3)
                if let place { Text(place.title).font(.lfCallout) }
            }
            .foregroundStyle(Theme.tealLabel)
            .frame(minWidth: 32, minHeight: 36, alignment: .leading)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityLabel(place.map { "Goes to: \($0.title)" } ?? "Choose where it goes first")
    }

    private var microphone: some View {
        Button(isListening ? "Stop" : "Dictate", systemImage: isListening ? "stop.fill" : "mic") {
            if isListening { dictation.release() } else { Task { await dictation.start(appendingTo: text, owner: id) } }
        }
        .labelStyle(.iconOnly)
        .font(.lfTitle3)
        .foregroundStyle(Theme.tealLabel)
        .buttonStyle(.borderless)
        .symbolEffect(.pulse, isActive: isListening)
        .frame(minWidth: 36, minHeight: 36)
    }

    private var sendButton: some View {
        Button(action: submit) {
            Image(systemName: "arrow.up")
                .font(.lfBodyMedium.weight(.semibold))
                .foregroundStyle(isEmpty ? Color.secondary : Color.white)
                .frame(width: 36, height: 36)
                .glassEffect(isEmpty ? Glass.regular : Glass.regular.tint(Theme.teal).interactive(), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(isEmpty)
        .accessibilityLabel("Send")
    }
}

enum ReturnKey {
    /// True when the only difference is one new line, wherever the cursor was.
    static func wasPressed(from old: String, to new: String) -> Bool {
        guard new.count == old.count + 1 else { return false }
        let same = zip(old, new).prefix { $0 == $1 }.count
        let at = new.index(new.startIndex, offsetBy: same)
        guard new[at] == "\n" else { return false }
        return String(new[..<at]) + String(new[new.index(after: at)...]) == old
    }
}
