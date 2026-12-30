import SwiftUI

/// A text area with a microphone. Speak or type; both are fine.
struct AnswerField: View {
    @Binding var text: String
    let dictation: Dictation
    /// Shorter, with the microphone tucked into the corner.
    var compact = false

    @State private var id = UUID()

    /// Where TextEditor puts its first line. iPhone adds 8 points above the
    /// text and the Mac adds none, so the placeholder follows each.
    #if os(iOS)
    private let firstLineInset: CGFloat = 8
    #else
    private let firstLineInset: CGFloat = 0
    #endif

    private var owns: Bool { dictation.owner == id }
    private var isListening: Bool { owns && dictation.isListening }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextEditor(text: $text)
                .font(.lfBody)
                .lineSpacing(4)
                .scrollContentBackground(.hidden)
                .frame(minHeight: compact ? 56 : 140)
                .padding(12)
                .padding(.trailing, compact ? 32 : 0)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(isListening ? Theme.ink : Theme.line, lineWidth: isListening ? 1.5 : 1)
                )
                .overlay(alignment: .topLeading) {
                    if text.isEmpty && !isListening {
                        Text(compact ? "Speak, or type." : "Speak, or type. There's no wrong answer.")
                            .font(.lfBody)
                            .foregroundStyle(.tertiary)
                            .lineSpacing(4)
                            .padding(.horizontal, 17)
                            .padding(.top, 12 + firstLineInset)
                            .allowsHitTesting(false)
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    if compact {
                        micButton
                            .labelStyle(.iconOnly)
                            .padding(12)
                    }
                }

            if !compact {
                HStack(spacing: 12) {
                    micButton
                    if isListening {
                        Text("Listening…")
                            .font(.lfCaption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if owns, let message = dictation.errorMessage {
                Text(message)
                    .font(.lfCaption)
                    .foregroundStyle(.secondary)
            }
        }
        .onChange(of: dictation.transcript) { _, newValue in
            if owns { text = newValue }
        }
        .onDisappear {
            if owns { dictation.release() }
        }
    }

    private var micButton: some View {
        Button {
            if isListening {
                dictation.release()
            } else {
                Task { await dictation.start(appendingTo: text, owner: id) }
            }
        } label: {
            Label(isListening ? "Stop" : "Dictate", systemImage: isListening ? "stop.fill" : "mic.fill")
                .font(.lfBodyMedium)
                .foregroundStyle(Theme.tealLabel)
        }
        .buttonStyle(.borderless)
        .symbolEffect(.pulse, isActive: isListening)
    }
}
