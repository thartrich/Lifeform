import Foundation

/// People sitting down with one joint page and passing the device around.
/// While there's a sitting, it's all Lifeform shows, on every window. It's
/// saved at each step, so quitting the app opens back on the same turn.
struct Sitting: Codable, Equatable {
    enum Stage: String, Codable {
        /// The device is on its way to the first person waiting.
        case handOver
        /// The first person waiting is answering.
        case ask
        /// Someone returning wants to step out.
        case steppingOut
        /// Someone said not this time, or stepped out.
        case declined, left
        /// Everyone has had a turn.
        case see, line, kept, leftOpen
    }

    var id = UUID()
    var pageKey: String
    /// Kept here because the page may be gone by the time it's needed.
    var owner: String
    var stage: Stage
    /// Who still has a turn in this round, in order. The first has the device.
    var waiting: [String] = []
    /// Which question they're on.
    var question = 0
    var draft = ""
    /// The device has been in someone else's hands, so getting back into the
    /// rest of Lifeform takes the owner. Nothing turns this off again.
    var isPassed = false

    // Writing the line.
    var line = ""
    var step = ""
    var yes: [String] = []

    /// The owner's own page, if the joint one became that.
    var becameKey: String?

    /// Changing the words clears every yes.
    mutating func write(line newLine: String? = nil, step newStep: String? = nil) {
        let before = (line, step)
        if let newLine { line = newLine }
        if let newStep { step = newStep }
        if before != (line, step) { yes = [] }
    }

    mutating func pass(to stage: Stage) {
        self.stage = stage
        draft = ""
        isPassed = true
    }

    // MARK: Saved between launches

    private static let key = "togetherSitting"

    static func save(_ sitting: Sitting?, in defaults: UserDefaults = .standard) {
        defaults.set(sitting.flatMap { try? JSONEncoder().encode($0) }, forKey: key)
        // Written out now, in case the app is quit the next moment.
        _ = defaults.synchronize()
    }

    /// One that can't be read still counts, so a damaged file never opens the lock.
    static func saved(in defaults: UserDefaults = .standard) -> Sitting? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return (try? JSONDecoder().decode(Sitting.self, from: data))
            ?? Sitting(pageKey: "", owner: "", stage: .leftOpen, isPassed: true)
    }
}
