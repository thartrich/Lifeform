import AVFoundation
import Foundation
import Observation
import Speech

/// On-device speech to text. Audio never leaves the device when the recognizer
/// supports on-device recognition (it does for English on current hardware).
@MainActor
@Observable
final class Dictation {
    private(set) var transcript = ""
    private(set) var isListening = false
    var errorMessage: String?
    /// The answer field that is being dictated into. Several fields can share
    /// one microphone, and only the owner receives the words.
    private(set) var owner: UUID?

    private let recognizer = SFSpeechRecognizer(locale: Locale.current) ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var prefix = ""
    private var session = UUID()

    /// Starts listening. Whatever is already written is kept and new speech is
    /// appended after it.
    func start(appendingTo existing: String, owner newOwner: UUID) async {
        stop()
        errorMessage = nil
        owner = newOwner
        let thisSession = UUID()
        session = thisSession
        guard await requestPermissions() else { return }
        guard session == thisSession else { return }
        guard let recognizer, recognizer.isAvailable else {
            errorMessage = "Speech recognition isn't available right now."
            return
        }

        let trimmed = existing.trimmingCharacters(in: .whitespacesAndNewlines)
        prefix = trimmed.isEmpty ? "" : trimmed + " "
        transcript = trimmed

        do {
            #if os(iOS)
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            #endif

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.addsPunctuation = true
            if recognizer.supportsOnDeviceRecognition {
                request.requiresOnDeviceRecognition = true
            }
            self.request = request

            let input = engine.inputNode
            guard input.outputFormat(forBus: 0).sampleRate > 0 else {
                errorMessage = "No microphone found."
                return
            }
            Self.installTap(on: input, feeding: request)
            engine.prepare()
            try engine.start()
            isListening = true

            task = Self.recognize(with: recognizer, request: request) { [weak self] text, isFinal, failed in
                Task { @MainActor in
                    guard let self, self.session == thisSession else { return }
                    if let text { self.transcript = self.prefix + text }
                    if isFinal || failed { self.stop() }
                }
            }
        } catch {
            errorMessage = "Couldn't start the microphone: \(error.localizedDescription)"
            stop()
        }
    }

    func stop() {
        if engine.isRunning {
            engine.stop()
        }
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.finish()
        request = nil
        task = nil
        isListening = false
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }

    /// Stops and lets go of the field, so late words don't overwrite an edit.
    func release() {
        session = UUID()
        stop()
        owner = nil
    }

    private func requestPermissions() async -> Bool {
        let speech = await withCheckedContinuation { (continuation: CheckedContinuation<SFSpeechRecognizerAuthorizationStatus, Never>) in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
        guard speech == .authorized else {
            errorMessage = "Allow Speech Recognition in Settings to dictate. You can always type instead."
            return false
        }
        guard await AVAudioApplication.requestRecordPermission() else {
            errorMessage = "Allow microphone access in Settings to dictate. You can always type instead."
            return false
        }
        return true
    }

    // The audio tap and recognition callbacks run off the main thread, so they
    // are set up outside the main actor.
    nonisolated private static func installTap(on input: AVAudioInputNode, feeding request: SFSpeechAudioBufferRecognitionRequest) {
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
    }

    nonisolated private static func recognize(
        with recognizer: SFSpeechRecognizer,
        request: SFSpeechAudioBufferRecognitionRequest,
        handler: @escaping @Sendable (String?, Bool, Bool) -> Void
    ) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            handler(result?.bestTranscription.formattedString, result?.isFinal ?? false, error != nil)
        }
    }
}
