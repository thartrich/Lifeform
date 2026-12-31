import Foundation
import Observation

/// One switch for Apple Intelligence across all of Lifeform. With it off, no
/// words are read to guess, pick or reflect, and every screen still works.
@Observable
final class Assist {
    static var shared: Assist { Keeping.pick(own) { Assist(in: Keeping.defaults) } }
    private static let own = Assist(in: .standard)
    private static let key = "usesAppleIntelligence"

    var isOn: Bool { didSet { defaults.set(isOn, forKey: Self.key) } }
    private let defaults: UserDefaults

    private init(in defaults: UserDefaults) {
        self.defaults = defaults
        // On until they turn it off, as it was before there was a switch.
        isOn = defaults.object(forKey: Self.key) as? Bool ?? true
    }
}
